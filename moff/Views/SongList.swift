import SwiftUI

/// 歌曲列表（原型 songRow / .list）：点行即播、以本列表为队列；左滑 84 露出「收藏 / 取消收藏」；正在播放曲名 accent。
struct SongList: View {
    let tracks: [Track]
    var thumb = true
    var topPadding: CGFloat = 2
    var bottomPadding: CGFloat = 24
    /// 回调 (下标, 本列表)，由页面决定：setQueue + 打开播放页。
    var onTap: (Int, [Track]) -> Void = { _, _ in }

    @Environment(PlayerStore.self) private var player
    @State private var openedID: String?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                SongRow(track: track, thumb: thumb, separator: index > 0,
                        isPlaying: player.current?.id == track.id,
                        isOpen: openedID == track.id,
                        onOpen: { openedID = track.id },
                        onClose: { if openedID == track.id { openedID = nil } },
                        onTap: { onTap(index, tracks) })
            }
        }
        .padding(.top, topPadding)
        .padding(.bottom, bottomPadding)
    }
}

/// 左滑停留位置只允许 0（关）或 84（开），过半为开。
private struct SwipeSnap: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.x = target.rect.minX > 42 ? 84 : 0
    }
}

private struct SongRow: View {
    let track: Track
    let thumb: Bool
    let separator: Bool
    let isPlaying: Bool
    let isOpen: Bool
    let onOpen: () -> Void
    let onClose: () -> Void
    let onTap: () -> Void

    @Environment(LibraryStore.self) private var library
    @State private var position = ScrollPosition(x: 0)
    private let snap = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.25)

    /// 行本身是一个横向 ScrollView：竖向拖动交给外层列表滚动，横向拖动露出右侧 84 宽动作区。
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                content.containerRelativeFrame(.horizontal)
                action.frame(width: 84)
            }
            .background(alignment: .trailing) { Palette.fill.frame(width: 84) }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        .scrollTargetBehavior(SwipeSnap())
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.x > 42 } action: { _, open in
            if open { onOpen() } else { onClose() }
        }
        .onChange(of: isOpen) { _, open in
            if !open, (position.point?.x ?? 0) > 0 { withAnimation(snap) { position.scrollTo(x: 0) } }
        }
    }

    private var content: some View {
        HStack(spacing: 12) {
            if thumb {
                ArtworkView(artwork: track.artwork, fallback: track.album).frame(width: 44, height: 44)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: 17, design: .serif))
                    .foregroundStyle(isPlaying ? Palette.accent : Palette.label)
                    .lineLimit(2)
                Text("\(track.artist) · \(track.album)")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.label2)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 12)
            Text(Format.time(track.duration))
                .font(.system(size: 13))
                .monospacedDigit()
                .foregroundStyle(Palette.label2)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 64)
        .background(Palette.bg)
        .overlay(alignment: .top) {
            if separator { Palette.sep.frame(height: 0.5).padding(.leading, 20) }
        }
        .contentShape(Rectangle())
        .onTapGesture { if isOpen { close() } else { onTap() } }
    }

    private var action: some View {
        Button {
            library.toggleFavorite(track.id)
        } label: {
            VStack(spacing: 4) {
                IconView(icon: track.isFavorite ? .heartFilled : .heart, size: 22)
                Text(track.isFavorite ? "取消收藏" : "收藏").font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(Palette.accent)
        }
        .buttonStyle(.plain)
    }

    private func close() {
        withAnimation(snap) { position.scrollTo(x: 0) }
        onClose()
    }
}
