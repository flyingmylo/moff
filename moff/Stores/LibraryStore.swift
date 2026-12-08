import Foundation
import Observation

/// 曲库：内存中的 [Track] 与 library.json 的读写、派生分组、导入流程（HANDOFF §3.4 / §7 第 2、3 步）。
@MainActor
@Observable
final class LibraryStore {
    private(set) var tracks: [Track] = []

    // 派生值：排序用的是本地化比较，整表重排要几十毫秒，所以只在 tracks 变化时算一次，不在 getter 里算。
    private(set) var sortedTracks: [Track] = []
    /// 收藏按曲名排序（HANDOFF §3.4：Track 只存 isFavorite，不记收藏时间）。
    private(set) var favorites: [Track] = []
    private(set) var recentTracks: [Track] = []
    /// 最近播放里出现过的专辑，按最近顺序去重。
    private(set) var recentAlbums: [Album] = []
    private(set) var albums: [Album] = []
    /// 歌手按 artist 字段分组，多歌手标签整体算一个。
    private(set) var artists: [Artist] = []

    private let fileURL = URL.applicationSupportDirectory.appending(path: "library.json")

    init() {
        tracks = Self.load(from: fileURL) ?? []
        recomputeAll()
        Task { await backfillMetadata() }
    }

    // MARK: - 派生

    private func recomputeAll() {
        sortedTracks = tracks.sorted { SortKey.less($0.title, $1.title) }
        favorites = sortedTracks.filter(\.isFavorite)
        let groups = Dictionary(grouping: tracks, by: \.album)
        albums = groups.map { name, ts in
            Album(name: name, artist: ts[0].artist, tracks: ts.sorted(by: SortKey.track))
        }.sorted { a, b in
            if a.name == MetadataReader.unknownAlbum { return b.name != MetadataReader.unknownAlbum }
            if b.name == MetadataReader.unknownAlbum { return false }
            return SortKey.less(a.name, b.name)
        }
        artists = Dictionary(grouping: tracks, by: \.artist).map { name, ts in
            let albums = Dictionary(grouping: ts, by: \.album)
                .map { Album(name: $0.key, artist: name, tracks: $0.value.sorted(by: SortKey.track)) }
                .sorted { SortKey.less($0.name, $1.name) }
            let ordered = ts.sorted { a, b in
                a.album != b.album ? SortKey.less(a.album, b.album) : SortKey.track(a, b)
            }
            return Artist(name: name, albums: albums, tracks: ordered)
        }.sorted { SortKey.less($0.name, $1.name) }
        recomputeRecent()
    }

    private func recomputeRecent() {
        recentTracks = tracks.filter { $0.lastPlayedAt != nil }.sorted { $0.lastPlayedAt! > $1.lastPlayedAt! }
        var seen: Set<String> = []
        recentAlbums = recentTracks.compactMap { track in
            guard !seen.contains(track.album) else { return nil }
            seen.insert(track.album)
            return album(named: track.album)
        }
    }

    func album(named name: String) -> Album? { albums.first { $0.name == name } }

    func artist(named name: String) -> Artist? { artists.first { $0.name == name } }

    // MARK: - 写入

    func contains(id: String) -> Bool { tracks.contains { $0.id == id } }

    func isFavorite(_ id: String) -> Bool { tracks.first { $0.id == id }?.isFavorite ?? false }

    func add(_ track: Track) {
        tracks.append(track)
        recomputeAll()
        save()
    }

    func toggleFavorite(_ id: String) {
        guard let i = tracks.firstIndex(where: { $0.id == id }) else { return }
        tracks[i].isFavorite.toggle()
        // sortedTracks 是 recomputeAll 时的拷贝，不同步这一份 favorites 就不会变。
        if let j = sortedTracks.firstIndex(where: { $0.id == id }) {
            sortedTracks[j].isFavorite = tracks[i].isFavorite
        }
        favorites = sortedTracks.filter(\.isFavorite)
        save()
    }

    /// 开始播放即记一次（原型 markPlayed）。只影响最近播放，不整表重排。
    func markPlayed(_ id: String) {
        guard let i = tracks.firstIndex(where: { $0.id == id }) else { return }
        tracks[i].playCount += 1
        tracks[i].lastPlayedAt = .now
        recomputeRecent()
        save()
    }

    /// 删除：先删 Documents/Music 下的文件，再移出记录并写盘；封面缓存按内容哈希共享，不动。
    func deleteTracks(_ ids: Set<String>) {
        for track in tracks where ids.contains(track.id) {
            try? FileManager.default.removeItem(at: track.url)
        }
        tracks.removeAll { ids.contains($0.id) }
        recomputeAll()
        save()
    }

    // MARK: - 导入

    enum ImportState {
        case idle
        case running(done: Int, total: Int)
        case finished(ImportSummary)
    }

    struct ImportSummary {
        var added = 0
        var skipped = 0
        var failed: [ImportFailure] = []
        var title: String {
            if added > 0 { return "导入完成" }
            return failed.isEmpty ? "没有新增的歌曲" : "导入失败"
        }
    }

    struct ImportFailure: Hashable {
        let name: String
        let reason: String
    }

    private(set) var importState = ImportState.idle

    var summary: ImportSummary? {
        if case .finished(let summary) = importState { return summary }
        return nil
    }

    @ObservationIgnored private var importTask: Task<Void, Never>?

    /// 选择的安全作用域 URL 只在当次有效：任务启动后立刻取访问权、在作用域内拷贝（HANDOFF §9）。
    func importFiles(from urls: [URL]) {
        guard importTask == nil else { return }
        importTask = Task {
            defer { importTask = nil }
            for url in urls {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let (candidates, unsupported) = await MusicImporter.collect(from: [url])
                let total = candidates.count + unsupported.count
                var summary = ImportSummary(failed: unsupported.map { ImportFailure(name: $0, reason: "不支持的格式") })
                importState = .running(done: 0, total: total)
                for (n, candidate) in candidates.enumerated() {
                    do {
                        let file = try await MusicImporter.copy(candidate, into: Self.musicDirectory)
                        if contains(id: file.hash) {
                            try? FileManager.default.removeItem(at: file.url)
                            summary.skipped += 1
                        } else {
                            let meta = await MetadataReader.read(url: file.url, fileName: candidate.fileName)
                            add(Track(id: file.hash, path: "Music/\(file.relativePath)", title: meta.title,
                                      artist: meta.artist, album: meta.album, trackNumber: meta.trackNumber,
                                      duration: meta.duration, artwork: meta.artwork,
                                      bytes: file.bytes, modifiedAt: file.modifiedAt))
                            summary.added += 1
                        }
                    } catch {
                        summary.failed.append(ImportFailure(name: candidate.fileName, reason: error.localizedDescription))
                    }
                    importState = .running(done: n + 1, total: total)
                }
                importState = .finished(summary)
            }
        }
    }

    func dismissImportSummary() { importState = .idle }

    static let musicDirectory = MusicImporter.musicDirectory()

    // MARK: - 元数据补读

    /// 第 2 步导入的记录没读标签（duration 为 0），启动时补读一次。
    private func backfillMetadata() async {
        let pending = tracks.filter { $0.duration == 0 }
        var changed = false
        for track in pending {
            let meta = await MetadataReader.read(url: track.url, fileName: (track.path as NSString).lastPathComponent)
            guard let i = tracks.firstIndex(where: { $0.id == track.id }) else { continue }
            tracks[i].title = meta.title
            tracks[i].artist = meta.artist
            tracks[i].album = meta.album
            tracks[i].trackNumber = meta.trackNumber
            tracks[i].duration = meta.duration
            tracks[i].artwork = meta.artwork
            changed = true
        }
        if changed {
            recomputeAll()
            save()
        }
    }

    // MARK: - 持久化

    /// 写盘放到后台，前一次写完再写下一次（后写的总是最新的快照）。
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    private func save() {
        let snapshot = tracks
        let url = fileURL
        let previous = saveTask
        saveTask = Task.detached {
            await previous?.value
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                try encoder.encode(snapshot).write(to: url, options: .atomic)
            } catch {
                print("library.json 写入失败: \(error)")
            }
        }
    }

    nonisolated private static func load(from url: URL) -> [Track]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode([Track].self, from: data)
    }
}
