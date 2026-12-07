# moff 图标

主图标采用 B0 双 f 字形，雾白背景与深绿符号。ff 来自 moff 名称末尾，也呼应乐谱中的 fortissimo（极强）；成对、倾斜的轮廓保留音符联想。

- 矢量源稿：`moff-icon.svg`，1024 × 1024 方形画布。
- 背景：雾白 `#E9EEE8`。
- 符号：深绿 `#28543C`。
- 正式资源：`../../moff/Assets.xcassets/AppIcon.appiconset/AppIcon.png`。

## 导出约定

从 SVG 导出 1024 × 1024 的 sRGB PNG，保持完整方形底色，不带透明通道，不预先裁圆角。保留源稿中字形比例与留白。图标圆角由 iOS 处理。

## 工程配置

`AppIcon.appiconset/Contents.json` 使用 iOS universal 1024 × 1024 图标槽位；工程的 `ASSETCATALOG_COMPILER_APPICON_NAME` 为 `AppIcon`。

修改 SVG 后需重新导出 PNG，并在 Xcode 重新构建运行。此图标配色独立于 App 界面的深浅色设置。
