import SwiftUI
import UniformTypeIdentifiers

/// 曲库根页面（原型 libraryPage）：右上搜索 + 设置（齿轮）；最近播放区块（无记录隐藏）；大标题 + 统计；入口行 专辑 → 歌曲 → 收藏 → 歌手。
struct LibraryView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(PlayerStore.self) private var player
    @State private var showImporter = false
    @State private var showPlayer = false
    @State private var path: [LibraryRoute] = []
    /// 歌曲 / 专辑页的编辑模式；编辑时隐藏迷你播放器。
    @State private var editing = false
    /// 点导入胶囊弹出的失败明细卡。
    @State private var showFailures = false

    var body: some View {
        ZStack {
            navigation
            PlayerView(isPresented: $showPlayer, navigate: open)
        }
    }

    /// 播放页点歌手 / 专辑名：栈顶已是同一页就不重复推入（播放页自己会收起）。
    private func open(_ route: LibraryRoute) {
        if path.last != route { path.append(route) }
    }

    private var navigation: some View {
        NavigationStack(path: $path) {
            root
                .navigationDestination(for: LibraryRoute.self) { route in destination(route) }
        }
        // 盖在栈底（推入页同样可见）。栈级 safeAreaInset 不会传到推入页的滚动内容，所以各页面自己留出底部边距。
        .overlay(alignment: .bottom) { miniPlayer }
        // 同样盖在栈上：导入胶囊在每页顶部可见，不跟着页面走。
        .overlay { importFeedback }
        .tint(Palette.accent)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.folder] + MusicImporter.supported,
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { library.importFiles(from: urls) }
        }
    }

    /// 播放页从底部滑入（原型 .player.open，.34s）；它一直挂在 ZStack 里，收起时在屏外。
    private func openPlayer() {
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.34)) { showPlayer = true }
    }

    // MARK: - 迷你播放器（所有页面底部；点按进播放页）

    @ViewBuilder private var miniPlayer: some View {
        if player.current != nil, !editing {
            MiniPlayerView()
                .background(Palette.bg.ignoresSafeArea(edges: .bottom))
                .onTapGesture(perform: openPlayer)
        }
    }

    // MARK: - 根页面

    private var root: some View {
        // 内容滚到状态栏下面（ZStack 忽略顶部安全区），顶栏高度 = 安全区顶 + 44。GeometryReader 自己不能忽略安全区，否则读到的 safeAreaInsets 是 0。
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Palette.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        rootBar(statusBar: geo.safeAreaInsets.top)
                        LargeTitle(title: "曲库", meta: library.tracks.isEmpty ? "" : Format.total(library.tracks))
                        recentSection
                        if library.tracks.isEmpty { emptyState } else { entryRows }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentMargins(.bottom, player.current == nil ? 0 : MiniPlayerView.height, for: .scrollContent)
            }
            .ignoresSafeArea(edges: .top)
        }
        // 根页面自绘页头，导航栏隐藏；标题仍要设，推入页的返回键文字取自它。
        .navigationTitle("曲库")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    /// 顶栏 = 状态栏高度 + 44 的玻璃圆，和系统导航栏几何一致。两个 44 玻璃圆按钮底对齐、间隔 8。玻璃圆用 glassEffect 手动画：系统 .glass 按钮样式会在 44 的 label 外再撑出 68×58。
    private func rootBar(statusBar: CGFloat) -> some View {
        HStack(spacing: 8) {
            Spacer()
            Button { path.append(.search) } label: {
                IconView(icon: .search, size: 21).frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.label)
            Button { path.append(.settings) } label: {
                IconView(icon: .settings, size: 21).frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.label)
        }
        .padding(.horizontal, 10)
        .frame(height: statusBar + 44, alignment: .bottom)
    }

    @ViewBuilder private var recentSection: some View {
        let recent = library.recentAlbums
        if !recent.isEmpty {
            SectionHead(title: "最近播放") { path.append(.recent) }
            Shelf(albums: recent)
        }
    }

    private var entryRows: some View {
        let albums = library.albums, artists = library.artists, favorites = library.favorites
        let entries: [(String, String, LibraryRoute)] = [
            ("专辑", "\(albums.count) 张", .albums),
            ("歌曲", "\(library.tracks.count) 首", .songs),
            ("收藏", "\(favorites.count) 首", .favorites),
            ("歌手", "\(artists.count) 位", .artists),
        ]
        return VStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                EntryRow(title: entry.0, value: entry.1) { path.append(entry.2) }
                    .overlay(alignment: .top) {
                        if index > 0 { Palette.sep.frame(height: 0.5).padding(.leading, 20) }
                    }
            }
        }
        .padding(.top, 14)
    }

    // MARK: - 子页面

    @ViewBuilder private func destination(_ route: LibraryRoute) -> some View {
        switch route {
        case .songs: SongsPage(onTap: { play($0, $1, route.title) }, editing: $editing)
        case .favorites: FavoritesPage(onTap: { play($0, $1, route.title) })
        case .albums: AlbumsPage(editing: $editing)
        case .artists: ArtistsPage()
        case .album(let name): AlbumPage(name: name, onTap: { play($0, $1, route.title) })
        case .artist(let name): ArtistPage(name: name, onTap: { play($0, $1, route.title) })
        case .recent: RecentPage(onTap: { play($0, $1, route.title) })
        case .search: SearchPage(onTap: { play($0, $1, route.title) })
        case .settings: SettingsPage(onImport: { showImporter = true })
        }
    }

    private func play(_ index: Int, _ tracks: [Track], _ title: String) {
        guard tracks.indices.contains(index) else { return }
        player.setQueue(tracks, startAt: index, context: title)
        openPlayer()
    }

    // MARK: - 导入反馈（胶囊 + 失败明细卡；盖在导航栈上，每页可见）

    private var importFeedback: some View {
        ZStack(alignment: .top) {
            ImportToast(onTapFailures: { showFailures = true })
                // 导航栏 44 + 8。overlay 从安全区顶起算，根页顶栏和系统导航栏一样是状态栏 + 44。
                .padding(.top, 52)
            if showFailures, let summary = library.summary { summaryCard(summary) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.easeOut(duration: 0.22), value: showFailures)
    }

    // MARK: - 空状态

    private var emptyState: some View {
        VStack(spacing: 0) {
            Text("还没有音乐")
                .font(.system(size: 22, weight: .regular, design: .serif))
                .foregroundStyle(Palette.label)
            Text("从「文件」导入本地音乐\n支持 MP3 / M4A / WAV / FLAC")
                .font(.system(size: 15))
                .foregroundStyle(Palette.label2)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
            Button { showImporter = true } label: {
                Text("从「文件」导入")
                    .font(.system(size: 15))
                    .foregroundStyle(Palette.label)
                    .padding(.horizontal, 20)
                    .frame(height: 44)
                    .background(Palette.bg)
                    .overlay { RoundedRectangle(cornerRadius: 8).stroke(Palette.edge, lineWidth: 1) }
            }
            .buttonStyle(.plain)
            .padding(.top, 28)
        }
        .padding(.top, 150)
        .frame(maxWidth: .infinity)
    }

    private func dismissSummary() {
        showFailures = false
        library.dismissImportSummary()
    }

    // MARK: - 导入失败明细卡（点胶囊弹出）

    private func summaryCard(_ summary: LibraryStore.ImportSummary) -> some View {
        AlertCard(title: summary.title, onScrimTap: dismissSummary, message: {
            Text(summaryLines(summary))
                .font(.system(size: 15))
                .foregroundStyle(Palette.label2)
                .multilineTextAlignment(.center)
                .padding(.top, 2)
                .padding(.bottom, summary.failed.isEmpty ? 16 : 8)
            if !summary.failed.isEmpty { failures(summary.failed) }
        }, actions: {
            AlertButton(title: "好", action: dismissSummary)
        })
    }

    private func failures(_ items: [LibraryStore.ImportFailure]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(items, id: \.self) { item in
                    Text("\(item.name) · \(item.reason)")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.label2)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(height: min(84, CGFloat(items.count) * 18))
        .padding(.top, 8)
        .padding(.bottom, 16)
        .overlay(alignment: .top) { Palette.sep.frame(height: 1) }
    }

    /// 「已添加 <b>3</b> 首」：数字用 label 色、500，其余沿用 Text 的样式。
    private func summaryLines(_ summary: LibraryStore.ImportSummary) -> AttributedString {
        var lines = [count("已添加 ", summary.added, " 首")]
        if summary.skipped > 0 { lines.append(count("跳过 ", summary.skipped, " 首（与曲库重复）")) }
        if !summary.failed.isEmpty { lines.append(count("失败 ", summary.failed.count, " 首")) }
        var text = AttributedString()
        for (i, line) in lines.enumerated() {
            if i > 0 { text += AttributedString("\n") }
            text += line
        }
        return text
    }

    private func count(_ prefix: String, _ n: Int, _ suffix: String) -> AttributedString {
        var text = AttributedString(prefix)
        var number = AttributedString("\(n)")
        number.font = .system(size: 13, weight: .medium)
        number.foregroundColor = Palette.label
        text += number
        text += AttributedString(suffix)
        return text
    }
}
