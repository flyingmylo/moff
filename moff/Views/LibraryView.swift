import SwiftUI
import UniformTypeIdentifiers

/// 第 2 步的临时根页面：曲库标题 + 导入状态 + 空状态 / 曲目列表 + 完成卡片。第 3 步整体换成正式曲库页。
struct LibraryView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(PlayerStore.self) private var player
    @State private var showImporter = false
    @State private var showPlayer = false

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    rootBar
                    largeTitle
                    importStatus
                    if library.tracks.isEmpty { emptyState } else { rows }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .ignoresSafeArea(edges: .top)
            if let summary = library.summary { summaryCard(summary) }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.folder] + MusicImporter.supported,
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { library.importFiles(from: urls) }
        }
        .fullScreenCover(isPresented: $showPlayer) { PlayerView() }
    }

    // MARK: 顶栏（96 高，含状态栏，按钮底对齐）。正式的搜索 + 「…」菜单第 3 步做。

    private var rootBar: some View {
        HStack {
            Spacer()
            Button("导入音乐") { showImporter = true }
                .font(.system(size: 15))
                .foregroundStyle(Palette.label)
                .padding(.horizontal, 10)
                .frame(height: 44)
        }
        .padding(.trailing, 10)
        .frame(height: 96, alignment: .bottom)
    }

    // MARK: 大标题（衬线 600 34/40）

    private var largeTitle: some View {
        Text("曲库")
            .font(.system(size: 34, weight: .semibold, design: .serif))
            .tracking(0.17)
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 4)
    }

    // MARK: 导入进度（只在导入中显示，大标题下一行）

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
                            Palette.accent.frame(width: geo.size.width * (total > 0 ? Double(done) / Double(total) : 0), height: 2)
                        }
                }
                .frame(height: 2)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
    }

    // MARK: 空状态（原型 .empty-state）

    private var emptyState: some View {
        VStack(spacing: 0) {
            Text("还没有音乐")
                .font(.system(size: 22, design: .serif))
                .lineSpacing(8)
                .foregroundStyle(Palette.label)
            Text("从「文件」导入本地音乐\n支持 MP3 / M4A / WAV / FLAC")
                .font(.system(size: 15))
                .lineSpacing(7)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.label2)
                .padding(.top, 10)
            Button("从「文件」导入") { showImporter = true }
                .font(.system(size: 15))
                .foregroundStyle(Palette.label)
                .padding(.horizontal, 20)
                .frame(height: 44)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Palette.edge, lineWidth: 1))
                .padding(.top, 28)
        }
        .padding(.top, 150)
        .frame(maxWidth: .infinity)
    }

    // MARK: 曲目列表（临时：曲名 + 歌手 · 专辑，点行即播）

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(Array(library.tracks.enumerated()), id: \.element.id) { index, track in
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.system(size: 17, design: .serif))
                        .lineLimit(2)
                    Text("\(track.artist) · \(track.album)")
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.label2)
                        .lineLimit(1)
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 64)
                .contentShape(Rectangle())
                .onTapGesture {
                    player.setQueue(library.tracks, startAt: index)
                    showPlayer = true
                }
            }
        }
        .padding(.top, 10)
    }

    // MARK: 完成卡片（原型 .alert）

    private func summaryCard(_ summary: LibraryStore.ImportSummary) -> some View {
        ZStack {
            Color.black.opacity(0.32).ignoresSafeArea()
            VStack(spacing: 0) {
                VStack(spacing: 4) {
                    Text(summary.title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.label)
                    Text(summaryLines(summary))
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.label2)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .padding(.top, 20)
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
