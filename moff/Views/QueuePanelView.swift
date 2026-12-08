import SwiftUI

/// 队列面板（原型 .sheet）：底部弹层，最高 76%；整个队列按原始顺序平铺（随机时也不重排），当前曲高亮，打开时滚到当前曲；左滑移除；点行切歌；
/// 下拉柄或标题、或在列表顶部继续向下拖，面板下拉超过 110 松手关闭，否则回弹。遮罩、滑入滑出动画和关闭流程在 PlayerView 里，本视图只有面板本身。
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
    @State private var pulling = false             // 列表区下拉已接管为面板拖动，直到松手
    @State private var pullBase: CGFloat = 0       // 接管那一刻的手指位移，面板从这里开始跟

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
                .visualEffect { content, geometry in
                    // 顶部回弹只交给面板：抵消列表自身的下移，让第一行始终贴住标题。
                    // 在滚动布局中直接修正，不经 @State 回传，避免交接时出现一帧错位。
                    content.offset(y: min(0, -geometry.frame(in: .scrollView(axis: .vertical)).minY))
                }
            }
            .scrollPosition($scroll)
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 0 } action: { _, new in
                scrolled = new
            }
            .simultaneousGesture(listDrag)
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

    /// 柄 + 标题：整块可拖。
    private var drag: some Gesture {
        // 面板会随手势移动，用屏幕坐标，避免局部坐标随 offset 改变而反向修正位移。
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { follow($0.translation.height) }
            .onEnded { finish($0.translation.height) }
    }

    /// 列表区：和 ScrollView 并挂，列表在顶部、竖向向下拖时接管为面板下拉。
    /// 手势中保持滚动启用，避免禁滚把已产生的顶部回弹突然归零；列表回弹的视觉位移在内容上抵消。
    private var listDrag: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { value in
                let h = value.translation.height
                if !pulling, !scrolled, h > abs(value.translation.width) {
                    pulling = true
                    pullBase = h   // 从接管那一刻的位移跟起，面板不从半路跳到位
                }
                guard pulling else { return }
                follow(h - pullBase)
            }
            .onEnded { value in
                guard pulling else { return }
                pulling = false
                finish(value.translation.height - pullBase)
            }
    }

    /// 跟手：面板位移不继承尚未结束的展开 / 回弹动画。
    private func follow(_ displacement: CGFloat) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { dragY = max(0, displacement) }
    }

    /// 松手：面板下拉超过 110 关闭，否则回弹。
    private func finish(_ displacement: CGFloat) {
        if displacement > 110 {
            close()
        } else {
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.34)) { dragY = 0 }
        }
    }

    private func row(_ track: Track, index: Int, separator: Bool = false) -> some View {
        // 随机时当前曲在播放顺序里的位置不等于它在面板里的行号，按 id 比
        let isCurrent = player.current?.id == track.id
        return SongRow(track: track, lead: .none, separator: separator,
                       isPlaying: isCurrent,
                       isOpen: openedID == track.id, action: .remove,
                       onOpen: { openedID = track.id },
                       onClose: { if openedID == track.id { openedID = nil } },
                       onAction: { player.removeFromQueue(at: index) },
                       onTap: { player.jumpTo(index) })
    }
}
