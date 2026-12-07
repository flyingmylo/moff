import SwiftUI

// MARK: - 路由

enum LibraryRoute: Hashable {
    case songs, albums, artists, favorites
    case album(String), artist(String)

    /// 本页标题（系统导航栏显示）。
    var title: String {
        switch self {
        case .songs: "歌曲"
        case .albums: "专辑"
        case .artists: "歌手"
        case .favorites: "收藏"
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

    var body: some View {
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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ArtworkView(artwork: album.artwork, fallback: album.name)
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
    }
}

/// 详情头（原型 .detail）：200 封面 + 两行标题 + 「歌手 · n 首」。
struct DetailHeader: View {
    let album: Album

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
        }
        .padding(.top, 10)
        .padding(.horizontal, 24)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 页面

struct SongsPage: View {
    var onTap: (Int, [Track]) -> Void
    @Environment(LibraryStore.self) private var library

    var body: some View {
        PageScaffold(title: "歌曲", header: { PageMeta(text: Format.total(library.sortedTracks)) }) {
            SongList(tracks: library.sortedTracks, onTap: onTap)
        }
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
            VStack(spacing: 0) {
                ForEach(Array(library.artists.enumerated()), id: \.element.id) { index, artist in
                    NavigationLink(value: LibraryRoute.artist(artist.name)) {
                        ItemRow(title: artist.name, sub: "\(artist.albums.count) 张专辑 · \(artist.tracks.count) 首")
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
    }
}

struct AlbumsPage: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        PageScaffold(title: "专辑", header: { PageMeta(text: "\(library.albums.count) 张") }) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), alignment: .leading, spacing: 20) {
                ForEach(library.albums) { album in
                    NavigationLink(value: LibraryRoute.album(album.name)) { AlbumCell(album: album) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 2)
            .padding(.bottom, 24)
        }
    }
}

struct AlbumPage: View {
    let name: String
    var onTap: (Int, [Track]) -> Void
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let album = library.album(named: name) ?? Album(name: name, artist: "", tracks: [])
        return PageScaffold(title: name, largeTitle: false, header: { DetailHeader(album: album) }) {
            SongList(tracks: album.tracks, onTap: onTap)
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
            SongList(tracks: artist.tracks, thumb: false, topPadding: 0, onTap: onTap)
        }
    }
}
