import SwiftUI

// MARK: - 路由

enum LibraryRoute: Hashable {
    case songs, albums, artists, favorites, recent, search, settings
    case album(String), artist(String)

    /// 本页标题（系统导航栏显示）。
    var title: String {
        switch self {
        case .songs: "歌曲"
        case .albums: "专辑"
        case .artists: "歌手"
        case .favorites: "收藏"
        case .recent: "最近播放"
        case .search: "搜索"
        case .settings: "设置"
        case .album(let name): name
        case .artist(let name): name
        }
    }
}

// MARK: - 共用组件

/// 根页面大标题块（原型 .large-title，根页面不用系统导航栏）：衬线 600 34/40 + 统计行。
struct LargeTitle: View {
    let title: String
    var meta = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 34, weight: .semibold, design: .serif)).tracking(0.17)
            if !meta.isEmpty {
                Text(meta).font(.system(size: 13)).foregroundStyle(Palette.label2).padding(.top, 6)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 大标题下的统计行（原型 .large-title .meta）；标题本身由系统导航栏画。
struct PageMeta: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Palette.label2)
            .monospacedDigit()
            .padding(.horizontal, 20)
            .padding(.top, 2)
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 区块标题（原型 .sec-head）：衬线 600 20，右侧统计。
struct SectionHead: View {
    let title: String
    var value = ""
    /// 非空时整行可点（原型 .sec-head.link）。
    var action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) { label }.buttonStyle(.plain)
        } else {
            label
        }
    }

    private var label: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(size: 20, weight: .semibold, design: .serif))
            Spacer()
            if !value.isEmpty {
                Text(value).font(.system(size: 13)).foregroundStyle(Palette.label2).monospacedDigit()
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 10)
        .contentShape(Rectangle())
    }
}

/// 分组小标题（原型 .group-head）：13 次级灰、字距 0.26。
struct GroupHead: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .tracking(0.26)
            .foregroundStyle(Palette.label2)
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 6)
    }
}

/// 横向封面架（原型 .shelf），格 112。
struct Shelf: View {
    let albums: [Album]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(albums) { album in
                    NavigationLink(value: LibraryRoute.album(album.name)) {
                        AlbumCell(album: album, width: 112)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 4)
        }
        .scrollIndicators(.hidden)
    }
}

struct AlbumCell: View {
    let album: Album
    var width: CGFloat?
    /// 非空 = 编辑模式，封面左上角显示选择圈。
    var selected: Bool?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ArtworkView(artwork: album.artwork, fallback: album.name)
                .overlay(alignment: .topLeading) {
                    if let selected { SelectionCircle(selected: selected).padding(6) }
                }
            Text(album.name).font(.system(size: 13, design: .serif)).lineLimit(2).padding(.top, 8)
            Text(album.artist).font(.system(size: 12)).foregroundStyle(Palette.label2).lineLimit(1).padding(.top, 2)
        }
        .frame(width: width, alignment: .leading)
    }
}

/// 根页面入口行（原型 .row）：56 高，右侧统计 + 细箭头。
struct EntryRow: View {
    let title: String
    let value: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Text(title).font(.system(size: 17))
            Spacer()
            Text(value).font(.system(size: 17)).foregroundStyle(Palette.label2).monospacedDigit()
            IconView(icon: .chevronRight, size: 8)
                .frame(width: 8, height: 14)
                .padding(.leading, 10)
                .foregroundStyle(Palette.label3)
        }
        .padding(.horizontal, 20)
        .frame(height: 56)
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
    }
}

/// 带副文案的跳转行（原型 .item，歌手列表用）。
struct ItemRow: View {
    let title: String
    let sub: String

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 17, design: .serif)).lineLimit(1)
                Text(sub).font(.system(size: 13)).foregroundStyle(Palette.label2).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 12)
            IconView(icon: .chevronRight, size: 8)
                .frame(width: 8, height: 14)
                .foregroundStyle(Palette.label3)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
    }
}

/// 详情头（原型 .detail）：200 封面 + 两行标题 + 「歌手 · n 首」+「播放全部」（居中，点击区 44 高，专辑为空时禁用）。
struct DetailHeader: View {
    let album: Album
    let onPlayAll: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ArtworkView(artwork: album.artwork, fallback: album.name).frame(width: 200, height: 200)
            Text(album.name)
                .font(.system(size: 22, weight: .medium, design: .serif))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.top, 18)
            Text("\(album.artist) · \(album.tracks.count) 首")
                .font(.system(size: 15))
                .foregroundStyle(Palette.label2)
                .padding(.top, 6)
            Button(action: onPlayAll) {
                HStack(spacing: 6) {
                    IconView(icon: .play, size: 14)
                    Text("播放全部")
                }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(album.tracks.isEmpty)
        }
        .padding(.top, 10)
        .padding(.horizontal, 24)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 编辑模式

/// 选择圈：24pt，accent 描边；选中 = accent 实心 + 底色对勾。
struct SelectionCircle: View {
    let selected: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(Palette.accent, lineWidth: 1.5)
            if selected {
                Circle().fill(Palette.accent)
                IconView(icon: .check, size: 14).foregroundStyle(Palette.bg)
            }
        }
        .frame(width: 24, height: 24)
    }
}

/// 编辑模式底部删除条：红色文字按钮，disabled 时变淡。
struct DeleteBar: View {
    let label: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .overlay(alignment: .top) { Palette.sep.frame(height: 0.5) }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .background(Palette.bg.ignoresSafeArea(edges: .bottom))
    }
}

// MARK: - 页面

/// 歌曲页：全库按曲名；编辑模式多选删除。
struct SongsPage: View {
    var onTap: (Int, [Track]) -> Void
    @Binding var editing: Bool
    @Environment(LibraryStore.self) private var library
    @Environment(PlayerStore.self) private var player
    @State private var selection: Set<String> = []
    @State private var showConfirm = false

    private var allSelected: Bool { !selection.isEmpty && selection.count == library.sortedTracks.count }

    var body: some View {
        PageScaffold(title: "歌曲", editing: editing, header: { PageMeta(text: Format.total(library.sortedTracks)) }) {
            SongList(tracks: library.sortedTracks, onTap: onTap, selection: editing ? $selection : nil)
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if editing {
                    Button(allSelected ? "取消全选" : "全选") {
                        selection = allSelected ? [] : Set(library.sortedTracks.map(\.id))
                    }
                    .disabled(showConfirm)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                if !library.sortedTracks.isEmpty {
                    Button(editing ? "取消" : "编辑") {
                        selection = []
                        showConfirm = false
                        editing.toggle()
                    }
                    .disabled(showConfirm)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if editing { DeleteBar(label: "删除（\(selection.count) 首）", enabled: !selection.isEmpty) { showConfirm = true } }
        }
        .overlay {
            if showConfirm {
                AlertCard(title: "删除 \(selection.count) 首？", onScrimTap: { showConfirm = false }, message: {
                    AlertMessage(text: "文件将从 Moff 中移除。")
                }, actions: {
                    AlertButton(title: "删除", role: .destructive, action: deleteSelection)
                    AlertButton(title: "取消") { showConfirm = false }
                })
            }
        }
        .animation(.easeOut(duration: 0.18), value: showConfirm)
        .animation(.easeOut(duration: 0.22), value: editing)
        .onDisappear { editing = false }
    }

    private func deleteSelection() {
        showConfirm = false
        player.removeTracks(with: selection)
        library.deleteTracks(selection)
        selection = []
        editing = false
    }
}

struct FavoritesPage: View {
    var onTap: (Int, [Track]) -> Void
    @Environment(LibraryStore.self) private var library

    var body: some View {
        PageScaffold(title: "收藏", header: { PageMeta(text: "\(library.favorites.count) 首") }) {
            if library.favorites.isEmpty {
                Text("还没有收藏的歌曲。在列表里左滑，或播放页点 ♥。")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.label2)
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
            } else {
                SongList(tracks: library.favorites, onTap: onTap)
            }
        }
    }
}

struct ArtistsPage: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        PageScaffold(title: "歌手", header: { PageMeta(text: "\(library.artists.count) 位") }) {
            itemList(library.artists.map { ($0.name, "\($0.albums.count) 张专辑 · \($0.tracks.count) 首", .artist($0.name)) })
        }
    }
}

/// 设置页（最小版）：目前只有「导入音乐」；关于 / 版本 / 签名到期 / 清理缺失以后按 HANDOFF 加。选择器挂在根导航上，选完仍停在本页。
struct SettingsPage: View {
    let onImport: () -> Void

    var body: some View {
        PageScaffold(title: "设置", header: { EmptyView() }) {
            Button(action: onImport) {
                HStack(spacing: 12) {
                    IconView(icon: .importMusic, size: 20).foregroundStyle(Palette.label2)
                    Text("导入音乐").font(.system(size: 17)).foregroundStyle(Palette.label)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .frame(height: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
    }
}

/// 可点的条目行列表（专辑 / 歌手 / 搜索结果共用），行间 0.5 分割线。
func itemList(_ rows: [(title: String, sub: String, route: LibraryRoute)]) -> some View {
    VStack(spacing: 0) {
        ForEach(Array(rows.enumerated()), id: \.element.route) { index, row in
            NavigationLink(value: row.route) {
                ItemRow(title: row.title, sub: row.sub)
            }
            .buttonStyle(.plain)
            .overlay(alignment: .top) {
                if index > 0 { Palette.sep.frame(height: 0.5).padding(.leading, 20) }
            }
        }
    }
    .padding(.top, 2)
    .padding(.bottom, 24)
}

struct AlbumsPage: View {
    @Binding var editing: Bool
    @Environment(LibraryStore.self) private var library
    @Environment(PlayerStore.self) private var player
    @State private var selection: Set<String> = []   // 专辑 id = 专辑名
    @State private var showConfirm = false

    private var selectedTrackIDs: Set<String> {
        Set(library.albums.filter { selection.contains($0.id) }.flatMap(\.tracks).map(\.id))
    }

    private var allSelected: Bool { !selection.isEmpty && selection.count == library.albums.count }

    var body: some View {
        let trackIDs = selectedTrackIDs
        PageScaffold(title: "专辑", editing: editing, header: { PageMeta(text: "\(library.albums.count) 张") }) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), alignment: .leading, spacing: 20) {
                ForEach(library.albums) { album in
                    if editing {
                        Button { toggle(album.id) } label: {
                            AlbumCell(album: album, selected: selection.contains(album.id)).frame(maxHeight: .infinity, alignment: .top).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    } else {
                        NavigationLink(value: LibraryRoute.album(album.name)) { AlbumCell(album: album).frame(maxHeight: .infinity, alignment: .top) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 2)
            .padding(.bottom, 24)
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if editing {
                    Button(allSelected ? "取消全选" : "全选") {
                        selection = allSelected ? [] : Set(library.albums.map(\.id))
                    }
                    .disabled(showConfirm)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                if !library.albums.isEmpty {
                    Button(editing ? "取消" : "编辑") {
                        selection = []
                        showConfirm = false
                        editing.toggle()
                    }
                    .disabled(showConfirm)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if editing { DeleteBar(label: "删除（\(selection.count) 张）", enabled: !selection.isEmpty) { showConfirm = true } }
        }
        .overlay {
            if showConfirm {
                AlertCard(title: "删除 \(selection.count) 张专辑（\(trackIDs.count) 首）？", onScrimTap: { showConfirm = false }, message: {
                    AlertMessage(text: "文件将从 Moff 中移除。")
                }, actions: {
                    AlertButton(title: "删除", role: .destructive) {
                        showConfirm = false
                        player.removeTracks(with: trackIDs)
                        library.deleteTracks(trackIDs)
                        selection = []
                        editing = false
                    }
                    AlertButton(title: "取消") { showConfirm = false }
                })
            }
        }
        .animation(.easeOut(duration: 0.18), value: showConfirm)
        .animation(.easeOut(duration: 0.22), value: editing)
        .onDisappear { editing = false }
    }

    private func toggle(_ id: String) {
        if !selection.insert(id).inserted { selection.remove(id) }
    }
}

struct AlbumPage: View {
    let name: String
    var onTap: (Int, [Track]) -> Void
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let album = library.album(named: name) ?? Album(name: name, artist: "", tracks: [])
        return PageScaffold(title: name, largeTitle: false,
                            header: { DetailHeader(album: album, onPlayAll: { onTap(0, album.tracks) }) }) {
            SongList(tracks: album.tracks, lead: .number, showsSub: false, onTap: onTap)
        }
    }
}

struct ArtistPage: View {
    let name: String
    var onTap: (Int, [Track]) -> Void
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let artist = library.artist(named: name) ?? Artist(name: name, albums: [], tracks: [])
        return PageScaffold(title: name, header: {
            PageMeta(text: "\(artist.albums.count) 张专辑 · \(artist.tracks.count) 首")
        }) {
            SectionHead(title: "专辑")
            Shelf(albums: artist.albums)
            SectionHead(title: "歌曲")
            SongList(tracks: artist.tracks, lead: .none, topPadding: 0, onTap: onTap)
        }
    }
}

/// 最近播放（原型 recentPage）：按 lastPlayedAt 倒序，今天 / 昨天 / 本周 / 更早分组，行无缩略图。
struct RecentPage: View {
    var onTap: (Int, [Track]) -> Void
    @Environment(LibraryStore.self) private var library

    private struct Group {
        let name: String
        let offset: Int
        var tracks: [Track]
    }

    var body: some View {
        let recent = library.recentTracks
        PageScaffold(title: "最近播放", header: { PageMeta(text: "\(recent.count) 首") }) {
            if recent.isEmpty {
                Text("还没有播放记录。").font(.system(size: 13)).foregroundStyle(Palette.label2).padding(.horizontal, 20)
            } else {
                VStack(spacing: 0) {
                    ForEach(groups(recent), id: \.name) { group in
                        GroupHead(group.name)
                        SongList(tracks: group.tracks, lead: .none, topPadding: 0, bottomPadding: 0,
                                  onTap: { index, _ in onTap(group.offset + index, recent) })
                    }
                }
                .padding(.bottom, 24)
            }
        }
    }

    /// 入参已按 lastPlayedAt 倒序，分组只会依次出现、不重复。
    private func groups(_ tracks: [Track]) -> [Group] {
        let today = Calendar.current.startOfDay(for: .now)
        let day: TimeInterval = 86400
        func name(_ date: Date) -> String {
            let d = today.timeIntervalSince(date)
            if d <= 0 { return "今天" }
            if d <= day { return "昨天" }
            if d <= 6 * day { return "本周" }
            return "更早"
        }
        var result: [Group] = []
        for (index, track) in tracks.enumerated() {
            let n = name(track.lastPlayedAt ?? .distantPast)
            if result.last?.name == n {
                result[result.count - 1].tracks.append(track)
            } else {
                result.append(Group(name: n, offset: index, tracks: [track]))
            }
        }
        return result
    }
}

/// 搜索（原型只给了计划：搜索框置顶、实时过滤、歌曲 / 专辑 / 歌手三组、无结果空状态）。
struct SearchPage: View {
    var onTap: (Int, [Track]) -> Void
    @Environment(LibraryStore.self) private var library
    @State private var query = ""

    var body: some View {
        PageScaffold(title: "搜索", largeTitle: false, header: { EmptyView() }) { content }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
    }

    @ViewBuilder private var content: some View {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if keyword.isEmpty {
            EmptyView()
        } else {
            let tracks = library.sortedTracks.filter {
                $0.title.localizedStandardContains(keyword)
                    || $0.artist.localizedStandardContains(keyword)
                    || $0.album.localizedStandardContains(keyword)
            }
            let albums = library.albums.filter { $0.name.localizedStandardContains(keyword) }
            let artists = library.artists.filter { $0.name.localizedStandardContains(keyword) }
            if tracks.isEmpty && albums.isEmpty && artists.isEmpty {
                Text("没有找到「\(keyword)」").font(.system(size: 13)).foregroundStyle(Palette.label2).padding(.horizontal, 20)
            } else {
                VStack(spacing: 0) {
                    if !tracks.isEmpty {
                        SectionHead(title: "歌曲")
                        SongList(tracks: tracks, topPadding: 0) { index, _ in onTap(index, tracks) }
                    }
                    if !albums.isEmpty {
                        SectionHead(title: "专辑")
                        itemList(albums.map { ($0.name, "\($0.tracks.count) 首", .album($0.name)) })
                    }
                    if !artists.isEmpty {
                        SectionHead(title: "歌手")
                        itemList(artists.map { ($0.name, "\($0.albums.count) 张专辑 · \($0.tracks.count) 首", .artist($0.name)) })
                    }
                }
                .padding(.bottom, 24)
            }
        }
    }
}
