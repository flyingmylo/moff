import SwiftUI

/// 队列面板（原型 .sheet）：底部弹层，最高 76%；三段「正在播放 / 接下来 · n 首 / 已播放 · n 首（淡显）」；左滑移除；点行切歌。
struct QueuePanelView: View {
    /// 关闭请求（点遮罩）。
    var dismiss: () -> Void

    @Environment(PlayerStore.self) private var player
    @State private var openedID: String?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture(perform: dismiss)
                    .transition(.opacity)
                panel
                    .frame(maxHeight: geo.size.height * 0.76)
                    .background(Palette.bg)
                    .overlay(alignment: .top) { Palette.sep.frame(height: 1) }
                    .transition(.move(edge: .bottom))
            }
        }
        .ignoresSafeArea()
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(Palette.label3)
                .frame(width: 36, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(player.context)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.label)
                Text("\(player.queue.count) 首")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.label2)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 6)
            .opacity(player.queue.isEmpty ? 0 : 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if player.queue.isEmpty {
                        Text("队列为空。")
                            .font(.system(size: 13))
                            .foregroundStyle(Palette.label2)
                            .padding(.horizontal, 20)
                    } else {
                        if let current = player.current {
                            groupHead("正在播放")
                            row(current, index: player.currentIndex)
                        }
                        let upcoming = Array(player.queue[(player.currentIndex + 1)...])
                        if !upcoming.isEmpty {
                            groupHead("接下来 · \(upcoming.count) 首")
                            ForEach(Array(upcoming.enumerated()), id: \.element.id) { offset, track in
                                row(track, index: player.currentIndex + 1 + offset, separator: offset > 0)
                            }
                        }
                        let played = Array(player.queue[..<player.currentIndex])
                        if !played.isEmpty {
                            groupHead("已播放 · \(played.count) 首")
                            ForEach(Array(played.enumerated()), id: \.element.id) { offset, track in
                                row(track, index: offset, separator: offset > 0, dimmed: true)
                            }
                        }
                    }
                }
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func groupHead(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .tracking(0.26)
            .foregroundStyle(Palette.label2)
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 6)
    }

    private func row(_ track: Track, index: Int, separator: Bool = false, dimmed: Bool = false) -> some View {
        SongRow(track: track, thumb: index == player.currentIndex, separator: separator,
                isPlaying: index == player.currentIndex,
                isOpen: openedID == track.id, action: .remove, dimmed: dimmed,
                onOpen: { openedID = track.id },
                onClose: { if openedID == track.id { openedID = nil } },
                onAction: { player.removeFromQueue(at: index) },
                onTap: { player.jumpTo(index) })
    }
}
