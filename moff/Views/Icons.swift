import SwiftUI

/// 线性图标，路径取自原型（viewBox 24），1.5px 圆头描边，随尺寸等比放大。
nonisolated enum Icon {
    case play, pause, prev, next, shuffle, loop, loopOne, queue, heart, heartFilled
    case chevronRight, search, importMusic, remove, handle, check, settings

    /// 原型里用 fill 而非 stroke 的图标。
    var isFilled: Bool {
        switch self {
        case .play, .heartFilled: true
        default: false
        }
    }

    var path: Path {
        var p = Path()
        switch self {
        case .play:
            polyline(&p, [(7.5, 4.8), (7.5, 19.2), (19.5, 12)], close: true)
        case .pause:
            for x in [8.5, 15.5] { polyline(&p, [(x, 5), (x, 19)]) }
        case .prev:
            polyline(&p, [(6, 5.5), (6, 18.5)])
            polyline(&p, [(19, 6.6), (19, 17.4), (9.5, 12)], close: true)
        case .next:
            polyline(&p, [(18, 5.5), (18, 18.5)])
            polyline(&p, [(5, 6.6), (5, 17.4), (14.5, 12)], close: true)
        case .shuffle:
            polyline(&p, [(3, 7), (6.4, 7), (17.6, 17), (21, 17)])
            polyline(&p, [(3, 17), (6.4, 17), (9.2, 14.5)])
            polyline(&p, [(14.8, 9.5), (17.6, 7), (21, 7)])
            polyline(&p, [(18.5, 4), (21.5, 7), (18.5, 10)])
            polyline(&p, [(18.5, 14), (21.5, 17), (18.5, 20)])
        case .loop:
            Self.loop(&p)
        case .loopOne:
            Self.loop(&p)
            polyline(&p, [(10.6, 10.9), (12, 9.5), (12, 14.5)])
        case .queue:
            for (x, y) in [(16.0, 6.5), (16.0, 12), (12.0, 17.5)] { polyline(&p, [(4, y), (x, y)]) }
            polyline(&p, [(20, 6.5), (20, 15.3)])
            p.addEllipse(in: CGRect(x: 16, y: 15, width: 4, height: 4))
        case .heart, .heartFilled:
            Self.heart(&p)
        case .chevronRight:
            polyline(&p, [(9, 18), (15, 12), (9, 6)])
        case .search:
            p.addEllipse(in: CGRect(x: 4, y: 4, width: 14, height: 14))
            polyline(&p, [(21, 21), (16.7, 16.7)])
        case .settings:
            // 齿轮：8 齿外廓（齿顶 r8.5、齿根 r6.8）+ 中孔 r2.8，点用极坐标算。
            var pts: [(Double, Double)] = []
            for k in 0..<8 {
                for (da, r) in [(-15.0, 6.8), (-10, 8.5), (10, 8.5), (15, 6.8)] {
                    let a = Double(k) * 45 + da
                    pts.append((12 + cos(a * .pi / 180) * r, 12 + sin(a * .pi / 180) * r))
                }
            }
            polyline(&p, pts, close: true)
            p.addEllipse(in: CGRect(x: 9.2, y: 9.2, width: 5.6, height: 5.6))
        case .remove:
            // ×：不用横杠，细横线和拖动把手的三条线分不开；边长 10 个单位，和把手一样高
            polyline(&p, [(7, 7), (17, 17)])
            polyline(&p, [(17, 7), (7, 17)])
        case .handle:
            // 拖动把手：三条横线（原型没有排序，自己定的）
            for y in [7.0, 12, 17] { polyline(&p, [(5, y), (19, y)]) }
        case .check:
            polyline(&p, [(5, 12.5), (10, 17.5), (19, 7)])
        case .importMusic:
            polyline(&p, [(12, 3.5), (12, 14.5)])
            polyline(&p, [(7.5, 10.5), (12, 15), (16.5, 10.5)])
            polyline(&p, [(4, 14.5), (4, 17.5)])
            p.addArc(center: point(7, 17.5), radius: 3, startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
            polyline(&p, [(7, 20.5), (17, 20.5)])
            p.addArc(center: point(17, 17.5), radius: 3, startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
            polyline(&p, [(20, 17.5), (20, 14.5)])
        }
        return p
    }

    /// 列表循环 / 单曲循环共用的双向箭头环（原型 repeat 图标）。
    private static func loop(_ p: inout Path) {
        polyline(&p, [(17, 2.5), (21, 6.5), (17, 10.5)])
        p.move(to: point(3, 12))
        p.addLine(to: point(3, 10))
        p.addArc(center: point(6.5, 10), radius: 3.5,
                 startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.addLine(to: point(21, 6.5))
        polyline(&p, [(7, 21.5), (3, 17.5), (7, 13.5)])
        p.move(to: point(21, 12))
        p.addLine(to: point(21, 14))
        p.addArc(center: point(17.5, 14), radius: 3.5,
                 startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: point(3, 17.5))
    }

    private static func heart(_ p: inout Path) {
        p.move(to: point(12, 20.3))
            p.addCurve(to: point(2.6, 10.6), control1: point(12, 20.3), control2: point(3.6, 15.4))
            p.addCurve(to: point(7.3, 4.3), control1: point(1.9, 7.3), control2: point(4.1, 4.3))
            p.addCurve(to: point(12, 7.2), control1: point(9.2, 4.3), control2: point(10.8, 5.4))
            p.addCurve(to: point(16.7, 4.3), control1: point(13.2, 5.4), control2: point(14.8, 4.3))
            p.addCurve(to: point(21.4, 10.6), control1: point(19.9, 4.3), control2: point(22.1, 7.3))
            p.addCurve(to: point(12, 20.3), control1: point(20.4, 15.4), control2: point(12, 20.3))
            p.closeSubpath()
    }
}

nonisolated private func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

nonisolated private func polyline(_ p: inout Path, _ points: [(Double, Double)], close: Bool = false) {
    for (i, pt) in points.enumerated() {
        if i == 0 { p.move(to: point(pt.0, pt.1)) } else { p.addLine(to: point(pt.0, pt.1)) }
    }
    if close { p.closeSubpath() }
}

struct IconView: View {
    let icon: Icon
    var size: CGFloat = 24

    var body: some View {
        // 统一用 fill 渲染（线图标先转成描边轮廊），避免 play / pause 切换时走不同分支产生渐变过渡。
        IconShape(icon: icon)
            .fill()
            .frame(width: size, height: size)
    }
}

private nonisolated struct IconShape: Shape {
    let icon: Icon

    func path(in rect: CGRect) -> Path {
        let path = icon.path.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
        if icon.isFilled { return path }
        return path.strokedPath(StrokeStyle(lineWidth: 1.5 * rect.width / 24, lineCap: .round, lineJoin: .round))
    }
}
