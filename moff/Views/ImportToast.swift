import SwiftUI

/// 导入反馈胶囊：盖在导航栈上，每页可见、停在顶部导航栏下方，用户不用跳页。
/// 进行中「正在导入 23 / 128」+ accent 细进度线；完成后换成摘要：无失败 3 秒自动消失，有失败停住、点按弹明细卡。
struct ImportToast: View {
    @Environment(LibraryStore.self) private var library
    /// 完成且有失败时点按。
    let onTapFailures: () -> Void

    /// 0 空闲 / 1 进行中 / 2 完成：只在这三档切换时做动画，进度跳格不动画。
    private var phase: Int {
        switch library.importState {
        case .idle: 0
        case .running: 1
        case .finished: 2
        }
    }

    var body: some View {
        Group {
            switch library.importState {
            case .idle:
                EmptyView()
            case .running(let done, let total):
                VStack(spacing: 6) {
                    Text("正在导入 \(done) / \(total)")
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(Palette.label)
                    GeometryReader { geo in
                        Palette.fill.frame(height: 2)
                            .overlay(alignment: .leading) {
                                Palette.accent.frame(width: geo.size.width * CGFloat(done) / CGFloat(max(total, 1)), height: 2)
                            }
                    }
                    // GeometryReader 也会抢光高度（overlay 里是整屏），外层限 2。
                    .frame(height: 2)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                // 定宽：GeometryReader 会抢光宽度，不定宽胶囊会被撑满。
                .frame(width: 180)
                .glassEffect(.regular, in: Capsule())
                .transition(.move(edge: .top).combined(with: .opacity))
            case .finished(let summary):
                Button(action: tap) {
                    Text(summaryText(summary))
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(Palette.label)
                        .lineLimit(1)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.22), value: phase)
        .task(id: phase) {
            guard case .finished(let summary) = library.importState, summary.failed.isEmpty else { return }
            try? await Task.sleep(for: .seconds(3))
            library.dismissImportSummary()
        }
    }

    /// 点按：无失败 = 关掉；有失败 = 弹明细卡。
    private func tap() {
        guard case .finished(let summary) = library.importState else { return }
        if summary.failed.isEmpty { library.dismissImportSummary() } else { onTapFailures() }
    }

    /// 「导入完成 · 已添加 3 · 跳过 1 · 失败 2」，为 0 的项不列。
    private func summaryText(_ summary: LibraryStore.ImportSummary) -> String {
        var parts = ["已添加 \(summary.added)"]
        if summary.skipped > 0 { parts.append("跳过 \(summary.skipped)") }
        if !summary.failed.isEmpty { parts.append("失败 \(summary.failed.count)") }
        return ([summary.title] + parts).joined(separator: " · ")
    }
}
