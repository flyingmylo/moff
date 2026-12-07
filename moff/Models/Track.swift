import Foundation

/// 里程碑 1 的临时结构：3 首内置歌曲按 ID3 标签写死。
/// 第 2 步换成正式字段（path / bytes / playCount / lastPlayedAt …）。
nonisolated struct Track: Sendable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let duration: Double
    let audio: String      // 资源文件名（含扩展名）
    let artwork: String?   // 封面资源文件名

    var url: URL? { Bundle.main.url(forResource: audio, withExtension: nil) }
    var artworkURL: URL? { artwork.flatMap { Bundle.main.url(forResource: $0, withExtension: nil) } }

    static let builtIn: [Track] = [
        Track(id: "coldplay-42", title: "42", artist: "Coldplay",
              album: "Viva La Vida or Death and All His Friends", duration: 237.4,
              audio: "Coldplay - 42.mp3", artwork: "Coldplay - 42.jpg"),
        Track(id: "coldplay-yellow", title: "Yellow", artist: "Coldplay", album: "Yellow",
              duration: 266.8, audio: "Coldplay - Yellow.mp3", artwork: "Coldplay - Yellow.jpg"),
        Track(id: "queen-aobtd", title: "Another One Bites the Dust", artist: "Queen",
              album: "Absolute Greatest", duration: 215.3,
              audio: "Queen - Another One Bites the Dust.mp3",
              artwork: "Queen - Another One Bites the Dust.png"),
    ]
}
