import SwiftUI

/// 队列面板（原型 .sheet）：底部弹层，最高 76%；整个队列按原始顺序平铺，当前曲高亮，打开时滚到当前曲；左滑移除；点行切歌。
struct QueuePanelView: View {
    /// 关闭请求（点遮罩）。
    var dismiss: () -> Void

    @Environment(PlayerStore.self) private var player
    @State private var openedID: String?
    @State private var scroll = ScrollPosition()   // 打开时滚到当前曲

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
                        // 整个队列按原始顺序平铺，当前曲高亮。
                        ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                            row(track, index: index, separator: index > 0)
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(.bottom, 120)
            }
            .scrollPosition($scroll)
            .scrollIndicators(.hidden)
            .onAppear { if let id = player.current?.id { scroll.scrollTo(id: id, anchor: .top) } }
        }
    }

    private func row(_ track: Track, index: Int, separator: Bool = false) -> some View {
        SongRow(track: track, thumb: index == player.currentIndex, separator: separator,
                isPlaying: index == player.currentIndex,
                isOpen: openedID == track.id, action: .remove,
                onOpen: { openedID = track.id },
                onClose: { if openedID == track.id { openedID = nil } },
                onAction: { player.removeFromQueue(at: index) },
                onTap: { player.jumpTo(index) })
    }
}
