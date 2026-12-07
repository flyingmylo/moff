import ImageIO
import SwiftUI
import UIKit

/// 封面：按显示尺寸用 ImageIO 降采样，内存缓存；无封面时显示色块 + 名称前两个字符（原型 .cover 的回落）。
struct ArtworkView: View {
    var artwork: String?
    var fallback = ""
    var cornerRadius: CGFloat = 2
    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    init(artwork: String? = nil, fallback: String = "", cornerRadius: CGFloat = 2) {
        self.artwork = artwork
        self.fallback = fallback
        self.cornerRadius = cornerRadius
        // 先用已解码的小图占位，大图解码完再替换：播放页滑入时不会先露出灰块。
        _image = State(initialValue: ArtworkCache.placeholder(named: artwork))
    }

    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width
            ZStack {
                Palette.fill
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Text(String(fallback.prefix(2)))
                        .font(.system(size: 13, weight: .semibold, design: .serif))
                        .tracking(0.26)
                        .foregroundStyle(.white.opacity(0.88))
                }
            }
            .frame(width: side, height: side)
            .task(id: "\(artwork ?? "")|\(Self.pixels(side, displayScale))") {
                image = ArtworkCache.placeholder(named: artwork)   // 换曲时不残留上一首的封面
                image = await ArtworkCache.image(named: artwork, maxPixel: Self.pixels(side, displayScale))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }

    private static func pixels(_ side: CGFloat, _ scale: CGFloat) -> Int { Int(ceil(side * scale)) }
}

/// 缩略图内存缓存（键 = 文件名 + 像素尺寸），解码在后台（HANDOFF §3.3 ImageIO）。
@MainActor
enum ArtworkCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 64 << 20
        return cache
    }()
    /// 小尺寸（≤ 256px）的解码结果另存一份，供大尺寸解码期间占位。
    private static let small: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 32 << 20
        return cache
    }()

    static func placeholder(named name: String?) -> UIImage? {
        guard let name else { return nil }
        return small.object(forKey: name as NSString)
    }

    static func image(named name: String?, maxPixel: Int) async -> UIImage? {
        guard let name, maxPixel > 0 else { return nil }
        let key = "\(name)|\(maxPixel)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let url = URL.applicationSupportDirectory.appending(path: "Artwork").appending(path: name)
        guard let image = await downsample(url, maxPixel: maxPixel) else { return nil }
        cache.setObject(image, forKey: key, cost: maxPixel * maxPixel * 4)
        if maxPixel <= 256 { small.setObject(image, forKey: name as NSString, cost: maxPixel * maxPixel * 4) }
        return image
    }

    @concurrent private static func downsample(_ url: URL, maxPixel: Int) async -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }
}
