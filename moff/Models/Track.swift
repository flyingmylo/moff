import Foundation

/// 曲库中的一首歌（HANDOFF §3.4）。
nonisolated struct Track: Codable, Identifiable, Sendable {
    var id: String            // 文件内容 SHA-256（十六进制），去重键
    var path: String          // 相对 Documents，如 "Music/专辑/01.mp3"
    var title: String
    var artist: String
    var album: String
    var trackNumber: Int? = nil
    var duration: Double = 0  // 秒；第 3 步读元数据前为 0
    var artwork: String? = nil // Application Support/Artwork/ 下的文件名
    var bytes: Int
    var modifiedAt: Date
    var isMissing = false
    var isFavorite = false
    var playCount = 0
    var lastPlayedAt: Date? = nil

    var url: URL { URL.documentsDirectory.appending(path: path) }
    var artworkURL: URL? {
        artwork.map { URL.applicationSupportDirectory.appending(path: "Artwork").appending(path: $0) }
    }
}
