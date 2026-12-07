import Foundation
import UniformTypeIdentifiers

/// 导入的单文件工作（HANDOFF §3.4 / §7 第 2 步）：展开选择、过滤格式、拷贝、哈希。
nonisolated enum MusicImporter {
    static let supported: [UTType] = ["mp3", "m4a", "wav", "flac"].compactMap { UTType(filenameExtension: $0) }

    struct Candidate: Sendable {
        let url: URL              // security-scoped 源文件
        let relativePath: String  // 相对 Documents/Music，保留文件夹层级
        var fileName: String { (relativePath as NSString).lastPathComponent }
    }

    struct Copied: Sendable {
        let url: URL          // Music 里的副本
        let relativePath: String // 实际落盘路径（同名时带序号）
        let hash: String
        let bytes: Int
        let modifiedAt: Date
    }

    /// 展开文件夹；音频但不在支持列表里的记为「不支持的格式」，图片等非音频文件直接忽略。
    @concurrent static func collect(from urls: [URL]) async -> (candidates: [Candidate], unsupported: [String]) {
        var candidates: [Candidate] = []
        var unsupported: [String] = []
        for url in urls {
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
            if !isDirectory {
                candidates.append(Candidate(url: url, relativePath: name(url)))
                continue
            }
            let folder = name(url)
            let root = url.path
            guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil) else { continue }
            while let file = enumerator.nextObject() as? URL {
                let fileName = name(file)
                if fileName.hasPrefix(".") {
                    enumerator.skipDescendants()
                    continue
                }
                let type = UTType(filenameExtension: file.pathExtension.lowercased())
                if supported.contains(where: { type?.conforms(to: $0) == true }) {
                    candidates.append(Candidate(url: file, relativePath: folder + "/" + String(file.path.dropFirst(root.count + 1))))
                } else if type?.conforms(to: .audio) == true {
                    unsupported.append(fileName)
                }
            }
        }
        return (candidates, unsupported)
    }

    /// 拷到 Music/<relativePath>（同名但内容未知时加序号），再对副本做哈希。
    @concurrent static func copy(_ candidate: Candidate, into music: URL) async throws -> Copied {
        let destination = availableDestination(in: music, relativePath: candidate.relativePath)
        try FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: candidate.url, to: destination)
        let values = try destination.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        return Copied(url: destination,
                      relativePath: String(destination.path.dropFirst(music.path.count + 1)),
                      hash: try await FileHasher.sha256(of: destination),
                      bytes: values.fileSize ?? 0,
                      modifiedAt: values.contentModificationDate ?? .now)
    }

    /// Documents/Music：不存在就建，并设为不备份 iCloud。
    static func musicDirectory() -> URL {
        var music = URL.documentsDirectory.appending(path: "Music")
        let fm = FileManager.default
        try? fm.createDirectory(at: music, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? music.setResourceValues(values)
        return music
    }

    private static func name(_ url: URL) -> String { (url.path as NSString).lastPathComponent }

    private static func availableDestination(in music: URL, relativePath: String) -> URL {
        let base = (relativePath as NSString).deletingPathExtension
        let ext = (relativePath as NSString).pathExtension
        var url = music.appending(path: relativePath)
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = music.appending(path: "\(base) \(n).\(ext)")
            n += 1
        }
        return url
    }
}
