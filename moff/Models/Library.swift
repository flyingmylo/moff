import Foundation

/// 排序键：剥离开头标点后按本地化顺序（原型 sortKey / byTitle）。
nonisolated enum SortKey {
    private static let locale = Locale(identifier: "zh_CN")

    static func strip(_ s: String) -> Substring { s.drop { !($0.isLetter || $0.isNumber) } }

    static func less(_ a: String, _ b: String) -> Bool {
        strip(a).compare(strip(b), options: [.caseInsensitive, .diacriticInsensitive, .numeric], locale: locale)
            == .orderedAscending
    }

    /// 曲目顺序：先序号（无序号排最后），再曲名。
    static func track(_ a: Track, _ b: Track) -> Bool {
        let an = a.trackNumber ?? Int.max, bn = b.trackNumber ?? Int.max
        return an != bn ? an < bn : less(a.title, b.title)
    }
}

/// 专辑 / 歌手由 [Track] 分组算出（HANDOFF §3.4）：专辑按专辑名，歌手按 artist 字段，多歌手标签不拆。
nonisolated struct Album: Identifiable, Sendable {
    let name: String
    let artist: String
    let tracks: [Track]
    var id: String { name }
    var artwork: String? { tracks.first?.artwork }
}

nonisolated struct Artist: Identifiable, Sendable {
    let name: String
    let albums: [Album]
    let tracks: [Track]
    var id: String { name }
}

nonisolated enum Format {
    /// m:ss
    static func time(_ seconds: Double) -> String {
        let s = Int(seconds.rounded())
        return "\(s / 60):\(String(format: "%02d", s % 60))"
    }

    /// 「n 首 · X 小时 Y 分」（原型 totalText）
    static func total(_ tracks: [Track]) -> String {
        let mins = Int((tracks.reduce(0) { $0 + $1.duration } / 60).rounded())
        return "\(tracks.count) 首 · \(mins / 60) 小时 \(mins % 60) 分"
    }
}
