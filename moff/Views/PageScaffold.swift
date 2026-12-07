import SwiftUI

/// 列表页 / 详情页骨架（原型 page()）：系统导航栏；大标题随内容滚动收成内联标题（系统行为）。
/// 详情页用内联模式，标题滚出后才显示（原型 .detail h2 锚点）。
struct PageScaffold<Header: View, Content: View>: View {
    let title: String
    var largeTitle = true
    /// 编辑模式：迷你播放器隐藏，底部不再让位。
    var editing = false
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: () -> Content

    @State private var headerHeight: CGFloat = 0
    @State private var scrolled = false
    @Environment(PlayerStore.self) private var player

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header()
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // 盖在栈底的迷你播放器不在安全区里，列表底部自己让出它的位置。
        .contentMargins(.bottom, player.current == nil || editing ? 0 : MiniPlayerView.height, for: .scrollContent)
        .background(Palette.bg)
        .navigationTitle(largeTitle ? title : "")
        .navigationBarTitleDisplayMode(largeTitle ? .large : .inline)
        .toolbar {
            if !largeTitle {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.label)
                        .lineLimit(1)
                        .padding(.horizontal, 36)
                        .opacity(scrolled ? 1 : 0)
                        .allowsHitTesting(false)
                }
            }
        }
        // contentOffset 在静止时等于 −contentInsets.top，两者相加就是相对内容起点的滚动距离。
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > headerHeight + 8
        } action: { _, value in
            withAnimation(.easeOut(duration: 0.15)) { scrolled = value }
        }
    }
}
