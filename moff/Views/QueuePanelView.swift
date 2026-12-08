import SwiftUI

/// 队列面板（原型 .sheet）：底部弹层，最高 76%；整个队列按原始顺序平铺（随机时也不重排），当前曲高亮，打开时滚到当前曲；左滑移除；点行切歌；
/// 下拉柄或标题超过 110 松手关闭，否则回弹。遮罩、滑入滑出动画和关闭流程在 PlayerView 里，本视图只有面板本身。
struct QueuePanelView: View {
    /// 面板最高多少（0.76 屏高，PlayerView 算好传入，关闭滑出距离和遮罩淡出也用它）。
    var maxHeight: CGFloat
    /// 下拉位移，跟手 / 回弹在这里改；关闭时由 PlayerView 把它滑到屏外再移除。遮罩随它变淡，所以状态在 PlayerView。
    @Binding var dragY: CGFloat
    /// 关闭请求（下拉超过阈值时）。
    var close: () -> Void

    @Environment(PlayerStore.self) private var player
    @State private var openedID: String?
    @State private var scroll = ScrollPosition()   // 打开时滚到当前曲
    @State private var scrolled = false            // 列表滚离顶部（内容钻到标题下面）时才显示标题下的细线

    var body: some View {
        panel
            .frame(maxHeight: maxHeight)
            .background(Palette.bg)
            .overlay(alignment: .top) { Palette.sep.frame(height: 1) }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .offset(y: dragY)
            .ignoresSafeArea()
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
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
                .padding(.bottom, 34)   // 面板背景延伸到 Home 指示条下面，末尾留出指示条的高度
            }
            .scrollPosition($scroll)
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 0 } action: { _, new in
                scrolled = new
            }
            .onAppear { if let id = player.current?.id { scroll.scrollTo(id: id, anchor: .top) } }
        }
    }

    // MARK: 顶部：柄 + 来源 / 首数，整块可下拉

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(Palette.label3)
                .frame(width: 36, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 12)   // 标题上下各 12，在柄和分隔线之间垂直居中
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
            .padding(.bottom, 12)
            .opacity(player.queue.isEmpty ? 0 : 1)
            // 通栏细线只在列表滚离顶部时出现（和导航栏一样），静止时靠留白区分。
            Palette.sep.frame(height: 0.5).opacity(scrolled ? 1 : 0).animation(.easeOut(duration: 0.2), value: scrolled)
        }
        .contentShape(Rectangle())
        .gesture(drag)
    }

    // MARK: 下拉超过 110 松手关闭，否则回弹（和播放页同一套参数）

    private var drag: some Gesture {
        // 面板会随手势移动，用屏幕坐标，避免局部坐标随 offset 改变而反向修正位移。
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { value in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { dragY = max(0, value.translation.height) }
            }
            .onEnded { value in
                if value.translation.height > 110 {
                    close()
                } else {
                    withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.34)) { dragY = 0 }
                }
            }
    }

    private func row(_ track: Track, index: Int, separator: Bool = false) -> some View {
        // 随机时当前曲在播放顺序里的位置不等于它在面板里的行号，按 id 比
        let isCurrent = player.current?.id == track.id
        return SongRow(track: track, thumb: isCurrent, separator: separator,
                       isPlaying: isCurrent,
                       isOpen: openedID == track.id, action: .remove,
                       onOpen: { openedID = track.id },
                       onClose: { if openedID == track.id { openedID = nil } },
                       onAction: { player.removeFromQueue(at: index) },
                       onTap: { player.jumpTo(index) })
    }
}
