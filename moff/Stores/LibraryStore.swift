import Foundation
import Observation

/// 曲库：内存中的 [Track] 与 library.json 的读写（HANDOFF §3.4）。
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
}
