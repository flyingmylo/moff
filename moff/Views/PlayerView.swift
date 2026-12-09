import SwiftUI
import UIKit

/// 播放页（HANDOFF §3.5 / 原型 .player）。数值按原型 CSS 换算。
struct PlayerView: View {
    @Environment(PlayerStore.self) private var player
    @Environment(LibraryStore.self) private var library
    /// 播放页常驻，收起时移到屏外；点歌后直接展开，不等待屏外视图的帧回调。
    @Binding var isPresented: Bool
    /// 点歌手 / 专辑名时推入对应页面；导航栈在 LibraryView 手里。
    var navigate: (LibraryRoute) -> Void
    @State private var scrub: Double?   // 拖动中的进度 0...1
    @State private var dragY: CGFloat = 0 // 下滑收起的位移
    /// 收起时整体移到屏外；1000 大于所有在售 iPhone 的屏高（最长 956）。
    private let hiddenOffset: CGFloat = 1000
    @State private var showQueue = false
    @State private var queueDragY: CGFloat = 0   // 队列面板下拉位移：跟手、回弹、关闭滑出都改它
    @State private var screenH: CGFloat = 0      // 整屏高度（含安全区）
    @State private var queueClosing = false      // 关闭动画进行中，重复点遮罩不再次触发
    @State private var toast: String?   // 切换播放模式后的文案提示，1 秒后消失

    private var duration: Double { player.duration }
    private var shown: Double { scrub.map { $0 * duration } ?? player.currentTime }

    var body: some View {
        ZStack {
            playerPage
            if showQueue {
                // transition 只对被 if 插入的这一层生效，只负责滑入；关闭走 closeQueue，移除时不要动画。
                Color.black.opacity(queueDim)
                    .ignoresSafeArea()
                    .onTapGesture(perform: closeQueue)
                    .transition(.opacity)
                QueuePanelView(maxHeight: panelH, dragY: $queueDragY, close: closeQueue)
                    .transition(.move(edge: .bottom))
                    // 关闭动画期间不再响应拖动 / 点击，否则面板会被拖回半路，动画结束时突然移除。
                    .allowsHitTesting(!queueClosing)
            }
        }
        // ZStack 本身只有安全区内的尺寸，加上下安全区才是整屏高度（面板高度的基准）。
        .onGeometryChange(for: CGFloat.self) {
            $0.size.height + $0.safeAreaInsets.top + $0.safeAreaInsets.bottom
        } action: { screenH = $0 }
        .offset(y: isPresented ? dragY : hiddenOffset)
        .allowsHitTesting(isPresented)
        .accessibilityHidden(!isPresented)
        .onChange(of: isPresented) { _, presented in
            if !presented {
                dragY = 0
                showQueue = false
                queueDragY = 0
            }
        }
    }

    /// 队列面板高度 = 0.76 屏高（QueuePanelView 的上限），遮罩淡出和关闭滑出距离都用它。
    private var panelH: CGFloat { screenH * 0.76 }
    /// 遮罩随面板下拉变淡，面板滑出屏（位移 = panelH）时正好淡完。
    private var queueDim: Double { 0.4 * (1 - min(queueDragY / max(panelH, 1), 1)) }

    private var playerPage: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                VStack(alignment: .leading, spacing: 0) {
                    artworkView
                        .padding(.top, 16)
                    caption
                    Spacer(minLength: 0)
                    progress
                    controlsMain
                    controlsSub
                }
                .containerRelativeFrame(.horizontal) { length, _ in length * 0.84 }
                .padding(.bottom, 64)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .gesture(dismissDrag)
    }

    // MARK: 关闭队列面板：点遮罩或下拉超过阈值

    /// 两步关闭：先把面板沿下拉位移滑出屏幕、遮罩随之淡出，完成后不复位动画直接移除。
    /// 不靠移除 transition：从点击 / 拖动手势回调触发的移除动画真机上不生效（探针里用定时器触发却正常，原因未查明）；
    /// 位移动画和播放页下滑收起是同一机制，真机已验证。
    private func closeQueue() {
        guard showQueue, !queueClosing else { return }
        queueClosing = true
        withAnimation(.easeInOut(duration: 0.3), completionCriteria: .logicallyComplete) {
            queueDragY = panelH   // 刚好出屏就停，不在屏外空滑
        } completion: {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                showQueue = false
                queueDragY = 0
                queueClosing = false
            }
        }
    }

    // MARK: 下滑超过 110 收起，否则回弹（原型 .player 的拖动逻辑）

    private var dismissDrag: some Gesture {
        // 页面本身会随手势移动，使用屏幕坐标，避免局部坐标随 offset 改变而反向修正位移。
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { value in
                // 跟手阶段不继承尚未结束的展开 / 回弹动画。
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { dragY = max(0, value.translation.height) }
            }
            .onEnded { value in
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.34)) {
                    // 同一次更新决定回弹或收起，不再依赖延时任务二次切换页面状态。
                    if value.translation.height > 110 { isPresented = false }
                    dragY = 0
                }
            }
    }

    // MARK: 顶部：收起柄 + 来源（46 高）

    private var topBar: some View {
        VStack(spacing: 9) {
            RoundedRectangle(cornerRadius: 2.5)
                .fill(Palette.label3)
                .frame(width: 36, height: 5)
            Text("正在播放 · \(player.context)")
                .font(.system(size: 12))
                .tracking(0.24)
                .foregroundStyle(Palette.mute)
                .lineLimit(1)
                .truncationMode(.tail)
                .containerRelativeFrame(.horizontal) { length, _ in length * 0.84 }
        }
        .padding(.top, 8)
        .frame(height: 46, alignment: .top)
        .frame(maxWidth: .infinity)
    }

    // MARK: 封面（宽 100%，直角）

    private var artworkView: some View {
        ArtworkView(artwork: player.current?.artwork, fallback: player.current?.album ?? "", cornerRadius: 0)
            .id(player.current?.artwork)   // 换封面即换身份：init 里同步拿到占位图，上滑第一帧就有图
    }

    // MARK: 曲名（衬线 22/28，两行）+ 歌手 · 专辑（15/20；歌手名、专辑名 accent 可点，点了收起本页并推入对应页）

    private var caption: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(player.current?.title ?? "")
                .font(.system(size: 22, weight: .medium, design: .serif))
                .lineSpacing(1.7)
                .lineLimit(2)
            if let track = player.current {
                HStack(spacing: 0) {
                    // 歌手名和分隔符先占位：放不下时只截专辑名尾部，和原来整行 Text 的规则一致。
                    link(track.artist, to: .artist(track.artist)).layoutPriority(1)
                    // VoiceOver 不单独念分隔符；不能在 HStack 上 combine，会把两个按钮合成一个。
                    Text(" · ").foregroundStyle(Palette.label2).layoutPriority(1).accessibilityHidden(true)
                    link(track.album, to: .album(track.album))
                }
                .font(.system(size: 15))
                .lineLimit(1)
            }
        }
        .padding(.top, 26)
        .padding(.bottom, 30)
    }

    /// 歌手 / 专辑名：accent 高亮，只有文字本身可点；点了收起本页，收完再推入对应页面。
    private func link(_ title: String, to route: LibraryRoute) -> some View {
        Button {
            // 先收起、收完再推入：两者同时进行时推入的前半段被播放页挡住，露出来像闪跳。
            // 收起用 easeInOut 0.35（对齐后面的系统推入）：页面从静止起步，手势收起那条快起步曲线在这里像突然掉下去。
            withAnimation(.easeInOut(duration: 0.35), completionCriteria: .logicallyComplete) {
                isPresented = false
            } completion: {
                // 收起途中又点开了播放页（迷你播放器在最后约 0.1s 已可点）就不推入，免得页面回弹时底下还在推。
                guard !isPresented else { return }
                navigate(route)
            }
        } label: {
            Text(title)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Palette.accent)
    }

    // MARK: 进度（52 高：线在 16，时间在 28；按下线加粗、圆点放大并显示，松手 seek 后回弹）

    private var progress: some View {
        GeometryReader { geo in
            let pressed = scrub != nil
            let line = pressed ? 4.0 : 2.0, dot = pressed ? 14.0 : 10.0
            let fraction = duration > 0 ? min(max(shown / duration, 0), 1) : 0
            VStack(alignment: .leading, spacing: 0) {
                Capsule().fill(Palette.fill)   // 两端半圆，加粗时半径跟着变
                    .frame(height: line)
                    .overlay(alignment: .leading) {
                        Capsule().fill(Palette.accent)
                            .frame(width: geo.size.width * fraction, height: line)
                            .overlay(alignment: .trailing) {
                                Circle().fill(Palette.accent)
                                    .frame(width: dot, height: dot)
                                    .offset(x: dot / 2)
                                    .opacity(pressed ? 1 : 0)
                            }
                    }
                    .frame(height: 2)   // 布局高度不变，加粗时向上下各长 1px，时间文字不动
                    .animation(.easeOut(duration: 0.2), value: pressed)
                times.padding(.top, 10)
            }
            .frame(height: 52, alignment: .top)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { scrub = clamp($0.location.x / geo.size.width) }
                    .onEnded { value in
                        player.seek(to: duration * clamp(value.location.x / geo.size.width))
                        scrub = nil
                    }
            )
        }
        .frame(height: 52)
    }

    private var times: some View {
        HStack {
            Text(fmt(shown))
            Spacer()
            Text("-" + fmt(duration - shown))
        }
        .font(.system(size: 11))
        .monospacedDigit()
        .foregroundStyle(Palette.label2)
    }

    // MARK: 控制：主一行（48 / 64）+ 次一行（36）

    private var controlsMain: some View {
        HStack {
            control(.prev, glyph: 30, size: 48, label: "上一首") { player.previous() }
            Spacer()
            control(player.isPlaying ? .pause : .play, glyph: 40, size: 64,
                    label: player.isPlaying ? "暂停" : "播放") { player.toggle() }
            Spacer()
            control(.next, glyph: 30, size: 48, label: "下一首") { player.next() }
        }
        .padding(.horizontal, 10)
        .padding(.top, 18)
    }

    private var controlsSub: some View {
        let favorite = player.current.map { library.isFavorite($0.id) } ?? false
        return HStack {
            subButton(player.mode.icon, isOn: false, label: player.mode.title) {
                player.mode = player.mode.next
                withAnimation(.easeOut(duration: 0.2)) { toast = player.mode.title }
            }
            .overlay(alignment: .bottom) { modeToast.offset(y: -38) }   // 文案贴在图标上方，不挤布局
            Spacer()
            subButton(.queue, isOn: false, label: "队列") {
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3)) { showQueue = true }
            }
            Spacer()
            subButton(favorite ? .heartFilled : .heart, isOn: favorite, label: favorite ? "取消收藏" : "收藏") {
                if let id = player.current?.id { library.toggleFavorite(id) }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 24)
    }

    private func subButton(_ icon: Icon, isOn: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            IconView(icon: icon, size: 21)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isOn ? Palette.accent : Palette.label2)
        .accessibilityLabel(label)
    }

    private func control(
        _ icon: Icon, glyph: CGFloat, size: CGFloat, label: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            IconView(icon: icon, size: glyph)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Palette.label)
        .accessibilityLabel(label)
    }

    // MARK: 模式提示：图标上方的文案，1 秒后淡出，不挤布局也不挡点击

    @ViewBuilder
    private var modeToast: some View {
        if let toast {
            Text(toast)
                .font(.system(size: 13))
                .foregroundStyle(Palette.label)
                .fixedSize()   // overlay 只给按钮宽，不加会一字一行
                .allowsHitTesting(false)
                .transition(.opacity)
                .task(id: toast) {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }   // 被新文案打断就别清掉它
                    withAnimation(.easeOut(duration: 0.25)) { self.toast = nil }
                }
        }
    }

    // MARK: 工具

    private func clamp(_ fraction: Double) -> Double { min(max(fraction, 0), 1) }

    private func fmt(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded(.down)))
        return "\(s / 60):\(String(format: "%02d", s % 60))"
    }
}

// MARK: - 播放模式的展示：切换顺序、文案、图标

private extension PlayMode {
    /// 点一下按 列表循环 → 随机循环 → 单曲循环 切换。
    var next: PlayMode {
        switch self {
        case .repeatAll: .shuffle
        case .shuffle: .repeatOne
        case .repeatOne: .repeatAll
        }
    }

    /// 切换后的提示文案，也是无障碍标签。
    var title: String {
        switch self {
        case .repeatAll: "列表循环"
        case .shuffle: "随机循环"
        case .repeatOne: "单曲循环"
        }
    }

    var icon: Icon {
        switch self {
        case .repeatAll: .loop
        case .shuffle: .shuffle
        case .repeatOne: .loopOne
        }
    }
}
