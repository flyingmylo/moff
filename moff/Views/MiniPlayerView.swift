import SwiftUI

/// 迷你播放器（原型 .mini）：40 封面 + 曲名（衬线 15）/ 歌手（12）+ 上一首 / 播放暂停 / 下一首；顶边 1pt 分割线上叠 accent 进度线。
/// 内容高 60，底部安全区由系统让出、背景延伸到屏底（原型 94 = 60 + 34）。无当前曲时由调用方隐藏。
struct MiniPlayerView: View {
    /// 整条高度；各页面的滚动内容底部要留出这个距离。
    static let height: CGFloat = 60
    @Environment(PlayerStore.self) private var player

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(artwork: player.current?.artwork, fallback: player.current?.album ?? "", cornerRadius: 2)
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 0) {
                Text(player.current?.title ?? "")
                    .font(.system(size: 15, design: .serif))
                    .foregroundStyle(Palette.label)
                    .lineLimit(1)
                Text(player.current?.artist ?? "")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.label2)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button { player.previous() } label: {
                IconView(icon: .prev, size: 21).frame(width: 36, height: 36).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.label2)
            .accessibilityLabel("上一首")
            Button { player.toggle() } label: {
                IconView(icon: player.isPlaying ? .pause : .play, size: 30)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.label)
            .accessibilityLabel(player.isPlaying ? "暂停" : "播放")
            Button { player.next() } label: {
                IconView(icon: .next, size: 21).frame(width: 36, height: 36).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.label2)
            .accessibilityLabel("下一首")
        }
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .frame(height: Self.height)
        .background(Palette.bg)
        .overlay(alignment: .top) { Palette.sep.frame(height: 1) }
        .overlay(alignment: .top) { progressLine }
        .contentShape(Rectangle())
    }

    /// 进度线：宽 = 已播 / 总长。
    private var progressLine: some View {
        GeometryReader { geo in
            Palette.accent.frame(width: geo.size.width * progress)
        }
        .frame(height: 1)
    }

    private var progress: Double {
        guard player.duration > 0 else { return 0 }
        return min(max(player.currentTime / player.duration, 0), 1)
    }
}
