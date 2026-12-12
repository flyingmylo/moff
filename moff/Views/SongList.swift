import SwiftUI

/// 行首：缩略图 / 序号（专辑页：15 次级灰等宽，28 宽右对齐，无序号留空）/ 无（纯文字行）。
enum RowLead { case thumb, number, none }

/// 歌曲列表（原型 songRow / .list）：点行即播、以本列表为队列；左滑 84 露出动作；正在播放曲名 accent。
struct SongList: View {
    let tracks: [Track]
    var lead: RowLead = .thumb
    /// 副标题「歌手 · 专辑」，专辑页关掉（专辑名行行相同）。
    var showsSub = true
    var topPadding: CGFloat = 2
    var bottomPadding: CGFloat = 24
    /// 回调 (下标, 本列表)，由页面决定：setQueue + 打开播放页。
    var onTap: (Int, [Track]) -> Void = { _, _ in }
    /// 非空 = 编辑模式：行首选择圈，点行勾选而不播放，左滑禁用。
    var selection: Binding<Set<String>>?

    @Environment(PlayerStore.self) private var player
    @Environment(LibraryStore.self) private var library
    @State private var openedID: String?

    var body: some View {
        // 每行含横向 ScrollView；只创建可见行，避免首次播放刷新整张曲库的行布局。
        LazyVStack(spacing: 0) {
            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                SongRow(track: track, lead: lead, showsSub: showsSub, separator: index > 0,
                        isPlaying: player.current?.id == track.id,
                        isOpen: openedID == track.id,
                        selection: selection,
                        onOpen: { openedID = track.id },
                        onClose: { if openedID == track.id { openedID = nil } },
                        onAction: { library.toggleFavorite(track.id) },
                        onTap: { onTap(index, tracks) })
            }
        }
        .padding(.top, topPadding)
        .padding(.bottom, bottomPadding)
        .onChange(of: selection == nil) { _, _ in openedID = nil }   // 进出编辑模式时收起已左滑的行
    }
}

/// 左滑停留位置只允许 0（关）或 84（开），过半为开。
private struct SwipeSnap: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.x = target.rect.minX > 42 ? 84 : 0
    }
}

struct SongRow: View {
    let track: Track
    var lead: RowLead = .thumb
    var showsSub = true
    var separator = false
    var isPlaying = false
    var isOpen = false
    var selection: Binding<Set<String>>? = nil
    let onOpen: () -> Void
    let onClose: () -> Void
    let onAction: () -> Void
    let onTap: () -> Void

    @Environment(LibraryStore.self) private var library
    @State private var position = ScrollPosition(x: 0)
    private let snap = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.25)

    /// 行本身是一个横向 ScrollView：竖向拖动交给外层列表滚动，横向拖动露出右侧 84 宽动作区。
    /// 编辑模式不用横向 ScrollView，直接放内容（选择圈 + 点按勾选）。
    var body: some View {
        if selection != nil {
            content {}
        } else {
            swipeable
        }
    }

    private var swipeable: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                content {}.containerRelativeFrame(.horizontal)
                actionButton.frame(width: 84)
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
        .onChange(of: isOpen) {
            _, open in
            if !open, (position.point?.x ?? 0) > 0 { withAnimation(snap) { position.scrollTo(x: 0) } }
        }
    }

    /// trailing = 时长后面的行尾控件，左滑行留空；左滑打开时点行先收起，不触发 onTap。
    private func content<Trailing: View>(@ViewBuilder trailing: @escaping () -> Trailing) -> some View {
        RowContent(track: track, lead: lead, showsSub: showsSub, separator: separator, isPlaying: isPlaying,
                   selection: selection, trailing: trailing, onTap: { if isOpen { close() } else { onTap() } })
    }

    private var actionButton: some View {
        Button(action: { onAction(); close() }) {
            VStack(spacing: 4) {
                // 传入的 track 是拷贝，收藏状态以曲库为准，别处收藏后这里才会跟着变。
                let isFavorite = library.isFavorite(track.id)
                IconView(icon: isFavorite ? .heartFilled : .heart, size: 22)
                Text(isFavorite ? "取消收藏" : "收藏")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Palette.accent)
        }
        .buttonStyle(.plain)
    }

    private func close() {
        withAnimation(snap) { position.scrollTo(x: 0) }
        onClose()
    }
}

/// 行的可见内容和点按：行首 + 曲名 / 副标题 + 时长 + 行尾控件（trailing），曲库行和队列行共用。
/// 编辑模式点行勾选，否则调 onTap。
private struct RowContent<Trailing: View>: View {
    let track: Track
    var lead: RowLead = .thumb
    var showsSub = true
    var separator = false
    var isPlaying = false
    var selection: Binding<Set<String>>? = nil
    @ViewBuilder let trailing: () -> Trailing
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let selection { SelectionCircle(selected: selection.wrappedValue.contains(track.id)) }
            switch lead {
            case .thumb:
                ArtworkView(artwork: track.artwork, fallback: track.album).frame(width: 44, height: 44)
            case .number:
                if let n = track.trackNumber {
                    Text("\(n)")
                        .font(.system(size: 15))
                        .monospacedDigit()
                        .foregroundStyle(Palette.label2)
                        .frame(width: 28, alignment: .trailing)
                } else {
                    Color.clear.frame(width: 28, height: 1)
                }
            case .none:
                EmptyView()
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: 17, design: .serif))
                    .foregroundStyle(isPlaying ? Palette.accent : Palette.label)
                    .lineLimit(2)
                if showsSub {
                    Text("\(track.artist) · \(track.album)")
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.label2)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 12)
            Text(Format.time(track.duration))
                .font(.system(size: 13))
                .monospacedDigit()
                .foregroundStyle(Palette.label2)
            trailing()
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 64)
        .background(Palette.bg)
        .overlay(alignment: .top) {
            if separator { Palette.sep.frame(height: 0.5).padding(.leading, 20) }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard let selection else { onTap(); return }
            if !selection.wrappedValue.insert(track.id).inserted { selection.wrappedValue.remove(track.id) }
        }
    }
}

/// 队列面板的行：不左滑，时长后放「移除」图标和拖动把手；点行切歌。
struct QueueRow<Drag: Gesture>: View {
    let track: Track
    var isPlaying = false
    var separator = false
    /// 把手上的拖动手势，由面板给（面板才知道队列和行位置）。
    let drag: Drag
    let onRemove: () -> Void
    let onTap: () -> Void

    var body: some View {
        RowContent(track: track, lead: .none, separator: separator, isPlaying: isPlaying,
                   trailing: {
                       // 两个图标挨得比 HStack 的默认间距近；把手点击区的最右 20 是行的留白，不算占位
                       HStack(spacing: 4) { removeButton; handle }
                           .padding(.trailing, -20)
                   }, onTap: onTap)
    }

    /// 拖动把手：按下即开始拖，不用长按。图标的右缘对齐行的 20 留白，和左边文字一样；
    /// 点击区 36 宽、整行高：图标左边约 6，右边一直到屏幕边。
    private var handle: some View {
        IconView(icon: .handle, size: 18)
            .foregroundStyle(Palette.label3)
            .padding(.trailing, 16)                  // 线的两端离图标视图边缘各有约 4
            .frame(width: 36, alignment: .trailing)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            // 高优先级：拖把手时列表一定不跟着滚（默认的先后关系真机上偶尔不生效）
            .highPriorityGesture(drag)
            // VoiceOver 拖不了，先不暴露这个元素。
            .accessibilityHidden(true)
    }

    /// 只从队列移除，不动曲库。点击区 36 宽、整行高，图标居中；要放在 label 里才算按钮的可点范围。
    private var removeButton: some View {
        Button(action: onRemove) {
            IconView(icon: .remove, size: 18)
                .frame(width: 36)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Palette.label3)
        .accessibilityLabel("从队列移除\(track.title)")
    }
}
