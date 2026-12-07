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

    /// 内置歌曲：只在第 2 步导入跑通前使用。
    static let builtIn: [Track] = [
        Track(id: "builtin-42", path: "Music/Coldplay - 42.mp3", title: "42", artist: "Coldplay",
              album: "Viva La Vida or Death and All His Friends", duration: 237.4,
              bytes: 9_603_415, modifiedAt: .now),
        Track(id: "builtin-yellow", path: "Music/Coldplay - Yellow.mp3", title: "Yellow",
              artist: "Coldplay", album: "Yellow", duration: 266.8,
              bytes: 4_311_191, modifiedAt: .now),
        Track(id: "builtin-aobtd", path: "Music/Queen - Another One Bites the Dust.mp3",
              title: "Another One Bites the Dust", artist: "Queen", album: "Absolute Greatest",
              duration: 215.3, bytes: 3_974_148, modifiedAt: .now),
    ]
}
