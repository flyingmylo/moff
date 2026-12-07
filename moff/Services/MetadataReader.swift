import AVFoundation
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// 读标签 / 时长 / 内嵌封面（HANDOFF §3.3 MetadataReader）。按 commonKey 匹配，兼容 FLAC 的 vorbis 注释。
nonisolated enum MetadataReader {
    struct Result: Sendable {
        var title: String
        var artist: String
        var album: String
        var trackNumber: Int?
        var duration: Double
        var artwork: String?   // Artwork/ 下的文件名
    }

    static let unknownArtist = "未知歌手"
    static let unknownAlbum = "未知专辑"

    static func artworkDirectory() -> URL {
        let url = URL.applicationSupportDirectory.appending(path: "Artwork")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// fileName：无标题时回退为去扩展名的文件名。
    @concurrent static func read(url: URL, fileName: String) async -> Result {
        let asset = AVURLAsset(url: url)
        let items = (try? await asset.load(.metadata)) ?? []
        var title: String?, artist: String?, album: String?, trackNumber: Int?, artworkData: Data?
        for item in items {
            guard let key = item.commonKey else { continue }
            switch key {
            case .commonKeyTitle where title == nil: title = await string(item)
            case .commonKeyArtist where artist == nil: artist = await string(item)
            case .commonKeyAlbumName where album == nil: album = await string(item)
            case .commonKeyArtwork where artworkData == nil: artworkData = try? await item.load(.dataValue)
            default: break
            }
        }
        // 曲序号没有 commonKey：按原始键名匹配（ID3v2.2 TRK / ID3v2.3+ TRCK / vorbis TRACKNUMBER），形如 "3/12"。
        if trackNumber == nil {
            for item in items where item.commonKey == nil {
                let raw = (item.key as? String)?.uppercased()
                if raw == "TRK" || raw == "TRCK" || raw == "TRACKNUMBER" {
                    trackNumber = await string(item).flatMap { Int($0.prefix { $0 != "/" }) }
                    break
                }
            }
        }
        let seconds = (try? await asset.load(.duration))?.seconds ?? 0
        return Result(title: title ?? (fileName as NSString).deletingPathExtension,
                      artist: artist ?? unknownArtist,
                      album: album ?? unknownAlbum,
                      trackNumber: trackNumber,
                      duration: seconds.isFinite ? seconds : 0,
                      artwork: artworkData.flatMap(storeArtwork))
    }

    private static func string(_ item: AVMetadataItem) async -> String? {
        guard let value = try? await item.load(.stringValue) else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// 封面存为 Artwork/<图片内容 SHA-256>.<ext>，同图去重。
    private static func storeArtwork(_ data: Data) -> String? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let type = CGImageSourceGetType(source) as String?,
              let ext = UTType(type)?.preferredFilenameExtension else { return nil }
        let name = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() + "." + ext
        let url = artworkDirectory().appending(path: name)
        if !FileManager.default.fileExists(atPath: url.path) {
            do { try data.write(to: url, options: .atomic) } catch { return nil }
        }
        return name
    }
}
