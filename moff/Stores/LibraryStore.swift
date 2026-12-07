import Foundation
import Observation

/// 曲库：内存中的 [Track] 与 library.json 的读写，以及导入流程（HANDOFF §3.4 / §7 第 2 步）。
@MainActor
@Observable
final class LibraryStore {
    private(set) var tracks: [Track] = []

    private let fileURL = URL.applicationSupportDirectory.appending(path: "library.json")

    init() {
        tracks = Self.load(from: fileURL) ?? []
    }

    func contains(id: String) -> Bool { tracks.contains { $0.id == id } }

    func add(_ track: Track) {
        tracks.append(track)
        save()
    }

    /// 原子写入；失败只打日志（个人 App，暂无出错 UI）。
    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(tracks).write(to: fileURL, options: .atomic)
        } catch {
            print("library.json 写入失败: \(error)")
        }
    }

    nonisolated private static func load(from fileURL: URL) -> [Track]? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode([Track].self, from: data)
    }

    // MARK: 导入

    enum ImportState {
        case idle
        case running(done: Int, total: Int)
        case finished(ImportSummary)
    }

    struct ImportSummary {
        var added = 0
        var skipped = 0
        var failed: [ImportFailure] = []
        var title: String { added > 0 ? "导入完成" : failed.isEmpty ? "没有新增的歌曲" : "导入失败" }
    }

    struct ImportFailure: Hashable {
        let name: String
        let reason: String
    }

    private(set) var importState: ImportState = .idle
    @ObservationIgnored private var importTask: Task<Void, Never>?

    var summary: ImportSummary? {
        if case .finished(let summary) = importState { summary } else { nil }
    }

    /// 导入期间可继续操作 App；同一时间只跑一批。fileImporter 给的 URL 只在本次作用域内可读。
    func importFiles(from urls: [URL]) {
        guard importTask == nil, !urls.isEmpty else { return }
        importTask = Task {
            let scoped = urls.filter { $0.startAccessingSecurityScopedResource() }
            defer {
                scoped.forEach { $0.stopAccessingSecurityScopedResource() }
                importTask = nil
            }
            let (candidates, unsupported) = await MusicImporter.collect(from: urls)
            var summary = ImportSummary(failed: unsupported.map { ImportFailure(name: $0, reason: "不支持的格式") })
            importState = .running(done: 0, total: candidates.count)
            let music = MusicImporter.musicDirectory()
            for candidate in candidates {
                do {
                    let file = try await MusicImporter.copy(candidate, into: music)
                    if contains(id: file.hash) {
                        try? FileManager.default.removeItem(at: file.url)
                        summary.skipped += 1
                    } else {
                        add(Track(id: file.hash, path: "Music/\(file.relativePath)", title: candidate.fileName,
                                  artist: "未知歌手", album: "未知专辑",
                                  bytes: file.bytes, modifiedAt: file.modifiedAt))
                        summary.added += 1
                    }
                } catch {
                    summary.failed.append(ImportFailure(name: candidate.fileName, reason: error.localizedDescription))
                }
                if case .running(let done, let total) = importState {
                    importState = .running(done: done + 1, total: total)
                }
            }
            importState = .finished(summary)
        }
    }

    func dismissImportSummary() { importState = .idle }
}
