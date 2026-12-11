import SwiftUI

/// 队列面板（原型 .sheet）：底部弹层，最高 76%；整个队列按原始顺序平铺（随机时也不重排），当前曲高亮，打开时滚到当前曲；行尾「移除」图标（不左滑）和拖动把手（按住拖动排序）；点行切歌；
/// 下拉柄或标题、或在列表顶部继续向下拖，面板下拉超过 110 松手关闭，否则回弹。遮罩、滑入滑出动画和关闭流程在 PlayerView 里，本视图只有面板本身。
struct QueuePanelView: View {
    /// 面板最高多少（0.76 屏高，PlayerView 算好传入，关闭滑出距离和遮罩淡出也用它）。
    var maxHeight: CGFloat
    /// 下拉位移，跟手 / 回弹在这里改；关闭时由 PlayerView 把它滑到屏外再移除。遮罩随它变淡，所以状态在 PlayerView。
    @Binding var dragY: CGFloat
    /// 关闭请求（下拉超过阈值时）。
    var close: () -> Void

    @Environment(PlayerStore.self) private var player
    @State private var scroll = ScrollPosition()   // 打开时滚到当前曲
    @State private var scrolled = false            // 列表滚离顶部（内容钻到标题下面）时才显示标题下的细线
    @State private var pulling = false             // 列表区下拉已接管为面板拖动，直到松手
    @State private var pullBase: CGFloat = 0       // 接管那一刻的手指位移，面板从这里开始跟
    @State private var reorder: Reorder?           // 拖动排序进行中
    @State private var lift: CGFloat = 0           // 被拖行相对自然位置的位移，跟手
    @State private var layout = QueueLayout()      // 行位置和内容在屏幕上的位置；引用类型，写在几何回调里不触发刷新
    private let contentSpace = "queueContent"      // 行位置所在的坐标系（随内容滚动）
    @GestureState private var touching = false      // 把手手势还在进行；被打断时靠它复位
    private let settle = Animation.easeInOut(duration: 0.2)   // 让位和松手落位同一条曲线，让位行的位移才和归位相抵

    var body: some View {
        panel
            .frame(maxHeight: maxHeight)
            .background(Palette.bg)
            .overlay(alignment: .top) { Palette.sep.frame(height: 1) }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .offset(y: dragY)
            .ignoresSafeArea()
            // 手势被打断（系统手势、第二根手指）时 onEnded 不回调；GestureState 一定会复位，用它收尾：被拖行回原位，不改队列。
            // 正常松手是先 onEnded 再复位，这里不会再动。
            .onChange(of: touching) { _, active in
                guard !active, reorder != nil else { return }
                withAnimation(settle) { reorder = nil; lift = 0 }
            }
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
                            let dragging = reorder?.id == track.id
                            row(track, index: index, separator: index > 0 && !dragging)
                                .offset(y: dragging ? lift : shift(at: index))
                                // 放在 offset 之后量到的才是自然位置（不被 offset / 让位带偏）
                                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(contentSpace)) } action: {
                                    layout.frames[track.id] = $0
                                }
                                // 让位动画；被拖行的 shift 恒为 0，不受影响，跟手不延迟
                                .animation(settle, value: shift(at: index))
                                .zIndex(dragging ? 1 : 0)
                                .shadow(color: .black.opacity(dragging ? 0.15 : 0), radius: dragging ? 8 : 0, y: 3)
                        }
                    }
                }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { layout.content = $0 }
                .coordinateSpace(.named(contentSpace))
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

    /// 列表区：和 ScrollView 并挂，列表在顶部、竖向向下拖时接管为面板下拉；拖动排序进行中不接管。
    /// 手势中保持滚动启用，避免禁滚把已产生的顶部回弹突然归零；列表回弹的视觉位移在内容上抵消。
    private var listDrag: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { value in
                let h = value.translation.height
                // 按在把手上的触摸不接管：快速拖动时把手的第一次回调可能晚于这里，面板会先跟着下拉再弹回
                if !pulling, !scrolled, reorder == nil, !onHandle(value.startLocation), h > abs(value.translation.width) {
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

    /// 手指是不是按在某一行的把手上（行尾最后 40 宽）。
    private func onHandle(_ point: CGPoint) -> Bool {
        let x = point.x - layout.content.minX
        let y = point.y - layout.content.minY
        // 只看还在队列里的行：被移除的行位置还留着，别让它替空白区说话
        return player.queue.contains { track in
            guard let frame = layout.frames[track.id] else { return false }
            return (frame.minY...frame.maxY).contains(y) && x > frame.maxX - 40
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

    // MARK: 拖动排序：按住把手拖，被拖行跟手、其余行让位，松手落到当前行

    /// 把手手势：按下即开始；松手才改队列，拖动过程中队列不动。
    private func handleDrag(id: String) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($touching) { _, active, _ in active = true }
            .onChanged { value in
                if reorder == nil {
                    guard let index = player.queue.firstIndex(where: { $0.id == id }) else { return }
                    reorder = Reorder(id: id, from: index, slot: index)
                    // 万一下拉已经抢到这次触摸（行的位置还没量到时会发生）：面板立刻回位
                    if pulling { pulling = false; follow(0) }
                }
                lift = value.translation.height
                // 落点 = 中点在被拖行中点之上的其他行的数量
                let draggedMid = (layout.frames[id]?.midY ?? 0) + lift
                var slot = 0
                for other in player.queue where other.id != id {
                    if let frame = layout.frames[other.id], frame.midY < draggedMid { slot += 1 }
                }
                reorder?.slot = slot
            }
            .onEnded { _ in
                guard let r = reorder else { return }
                // 一起动画：被拖行从手指处落到新位置，让位行的位移和归位相抵，看上去不动
                withAnimation(settle) {
                    player.moveInQueue(from: r.from, to: r.slot)
                    reorder = nil
                    lift = 0
                }
            }
    }

    /// 让位：被拖行从 from 拖到 slot，中间的行按它的高度错开。
    private func shift(at index: Int) -> CGFloat {
        guard let reorder, index != reorder.from, let height = layout.frames[reorder.id]?.height else { return 0 }
        if index > reorder.from, index <= reorder.slot { return -height }
        if index < reorder.from, index >= reorder.slot { return height }
        return 0
    }

    private func row(_ track: Track, index: Int, separator: Bool = false) -> some View {
        // 随机时当前曲在播放顺序里的位置不等于它在面板里的行号，按 id 比
        let isCurrent = player.current?.id == track.id
        return QueueRow(track: track, isPlaying: isCurrent, separator: separator,
                        drag: handleDrag(id: track.id),
                        onRemove: { player.removeFromQueue(at: index) },
                        onTap: { player.jumpTo(index) })
    }
}

/// 一次拖动排序：拖的是哪首、原来在第几行、现在落到第几行。
private struct Reorder {
    var id: String
    var from: Int
    var slot: Int
}

/// 每行在内容里的自然位置，算落点和让位距离用；内容自己在屏幕上的位置，换算触摸起点用。引用类型，写入不触发刷新。
private final class QueueLayout {
    var frames: [String: CGRect] = [:]
    var content: CGRect = .zero
}
