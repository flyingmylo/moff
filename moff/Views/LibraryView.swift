import SwiftUI
import UniformTypeIdentifiers

/// 曲库根页面（原型 libraryPage）：右上搜索 + 「…」菜单；最近播放区块（无记录隐藏）；大标题 + 统计；入口行 专辑 → 歌曲 → 收藏 → 歌手。
struct LibraryView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(PlayerStore.self) private var player
    @State private var showImporter = false
    @State private var showMenu = false
    @State private var showPlayer = false
    @State private var path: [LibraryRoute] = []

    var body: some View {
        ZStack {
            navigation
            if showPlayer {
                PlayerView { showPlayer = false }
                    .transition(.move(edge: .bottom))
            }
        }
    }

    private var navigation: some View {
        NavigationStack(path: $path) {
            root
                .navigationDestination(for: LibraryRoute.self) { route in destination(route) }
        }
        // 盖在栈底（推入页同样可见）。栈级 safeAreaInset 不会传到推入页的滚动内容，所以各页面自己留出底部边距。
        .overlay(alignment: .bottom) { miniPlayer }
        .tint(Palette.accent)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.folder] + MusicImporter.supported,
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { library.importFiles(from: urls) }
        }
    }

    /// 播放页从底部滑入（原型 .player.open，.34s）。
    private func openPlayer() {
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.34)) { showPlayer = true }
    }

    // MARK: - 迷你播放器（所有页面底部；点按进播放页）

    @ViewBuilder private var miniPlayer: some View {
        if player.current != nil {
            MiniPlayerView()
                .background(Palette.bg.ignoresSafeArea(edges: .bottom))
                .onTapGesture(perform: openPlayer)
        }
    }

    // MARK: - 根页面

    private var root: some View {
        ZStack(alignment: .top) {
            Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    rootBar
                    recentSection
                    LargeTitle(title: "曲库", meta: library.tracks.isEmpty ? "" : Format.total(library.tracks))
                    importStatus
                    if library.tracks.isEmpty { emptyState } else { entryRows }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .ignoresSafeArea(edges: .top)
            .contentMargins(.bottom, player.current == nil ? 0 : MiniPlayerView.height, for: .scrollContent)
            if let summary = library.summary { summaryCard(summary) }
            if showMenu { menu }
        }
        // 根页面自绘页头，导航栏隐藏；标题仍要设，推入页的返回键文字取自它。
        .navigationTitle("曲库")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    /// 顶栏 96 高（含状态栏），两个 44 按钮底对齐。搜索页是后续阶段，先只显示图标。
    private var rootBar: some View {
        HStack(spacing: 0) {
            Spacer()
            Button { path.append(.search) } label: { IconView(icon: .search, size: 21).frame(width: 44, height: 44) }
                .buttonStyle(.plain)
                .foregroundStyle(Palette.label)
            Button { withAnimation(.easeOut(duration: 0.18)) { showMenu = true } } label: {
                IconView(icon: .more, size: 21).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.label)
        }
        .padding(.horizontal, 10)
        .frame(height: 96, alignment: .bottom)
    }

    @ViewBuilder private var recentSection: some View {
        let recent = library.recentAlbums
        if !recent.isEmpty {
            SectionHead(title: "最近播放", value: "\(library.recentTracks.count) 首") { path.append(.recent) }
            Shelf(albums: recent)
        }
    }

    private var entryRows: some View {
        let albums = library.albums, artists = library.artists, favorites = library.favorites
        let entries: [(String, String, LibraryRoute)] = [
            ("专辑", "\(albums.count)", .albums),
            ("歌曲", "\(library.tracks.count)", .songs),
            ("收藏", "\(favorites.count) 首", .favorites),
            ("歌手", "\(artists.count)", .artists),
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

    /// 「…」菜单（原型 .menu）：只含「导入音乐」；点遮罩关闭。
    private var menu: some View {
        ZStack(alignment: .topTrailing) {
            Palette.bg.opacity(0.001)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { closeMenu() }
            VStack(spacing: 0) {
                Button {
                    closeMenu()
                    showImporter = true
                } label: {
                    HStack(spacing: 12) {
                        IconView(icon: .importMusic, size: 20).foregroundStyle(Palette.label2)
                        Text("导入音乐").font(.system(size: 17)).foregroundStyle(Palette.label)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .frame(minWidth: 220)
            .padding(6)
            .background(Palette.menu)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1) }
            .shadow(color: .black.opacity(0.35), radius: 20, y: 12)
            .padding(.top, 100)
            .padding(.trailing, 10)
            .transition(.scale(scale: 0.6, anchor: .topTrailing).combined(with: .opacity))
        }
    }

    private func closeMenu() { withAnimation(.easeOut(duration: 0.18)) { showMenu = false } }

    // MARK: - 子页面

    @ViewBuilder private func destination(_ route: LibraryRoute) -> some View {
        switch route {
        case .songs: SongsPage(onTap: { play($0, $1, route.title) })
        case .favorites: FavoritesPage(onTap: { play($0, $1, route.title) })
        case .albums: AlbumsPage()
        case .artists: ArtistsPage()
        case .album(let name): AlbumPage(name: name, onTap: { play($0, $1, route.title) })
        case .artist(let name): ArtistPage(name: name, onTap: { play($0, $1, route.title) })
        case .recent: RecentPage(onTap: { play($0, $1, route.title) })
        case .search: SearchPage(onTap: { play($0, $1, route.title) })
        }
    }

    private func play(_ index: Int, _ tracks: [Track], _ title: String) {
        player.setQueue(tracks, startAt: index, context: title)
        openPlayer()
    }

    // MARK: - 导入进度（只在导入中显示，大标题下一行）

    @ViewBuilder private var importStatus: some View {
        if case .running(let done, let total) = library.importState {
            VStack(alignment: .leading, spacing: 8) {
                Text("正在导入 \(done) / \(total)")
                    .font(.system(size: 13))
                    .monospacedDigit()
                    .foregroundStyle(Palette.label2)
                GeometryReader { geo in
                    Palette.fill.frame(height: 2)
                        .overlay(alignment: .leading) {
                            Palette.accent.frame(width: geo.size.width * CGFloat(done) / CGFloat(max(total, 1)), height: 2)
                        }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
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

    // MARK: - 导入完成卡片

    private func summaryCard(_ summary: LibraryStore.ImportSummary) -> some View {
        ZStack {
            Color.black.opacity(0.32).ignoresSafeArea()
                .onTapGesture { library.dismissImportSummary() }
            VStack(spacing: 0) {
                Text(summary.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.label)
                Text(summaryLines(summary))
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.label2)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 18)
                if !summary.failed.isEmpty { failures(summary.failed) }
                Button("好") { library.dismissImportSummary() }
                    .font(.system(size: 17))
                    .foregroundStyle(Palette.accent)
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .overlay(alignment: .top) { Palette.sep.frame(height: 1) }
            }
            .frame(width: 280)
            .background(Palette.menu)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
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
            .padding(.horizontal, 20)
        }
        .frame(height: min(84, CGFloat(items.count) * 18))
        .padding(.top, 8)
        .padding(.top, 10)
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
