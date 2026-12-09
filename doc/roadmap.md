# Moff 开发计划

> 状态：草案 · 2026-12-09
>
> 适用于 1.0 上架及之后的迭代。只记决定和待办，不复述需求（需求见 `demo/prd.html`，工程细节见 `HANDOFF.md`）。

## 1. 目标

把 Moff 从个人自用项目转为 **App Store 公开发布 + 源码公开（source-available）**。

Moff 现状：iPhone 专用本地音乐播放器，SwiftUI，零第三方依赖。通过系统文件选择器把 MP3 / M4A / WAV / FLAC 拷入 `Documents/Music/`，读取标签与封面；支持队列、随机 / 循环、收藏、最近播放、搜索、锁屏与控制中心控制；界面基于 Liquid Glass。

非目标（与 PRD 一致）：登录、服务端、在线流媒体、歌词 / EQ、`.ncm` / `.qmc` / APE、iPad 专项适配、Android。

## 2. 已定决策

| 项目 | 结论 | 理由 |
|---|---|---|
| 分发 | App Store；源码在 GitHub 公开 | |
| 开源协议 | 自写 source-available 协议（`LICENSE`）：允许查看 / 修改 / 自用 / fork；禁止商用；禁止未经书面许可在应用商店发布衍生 app；名称与图标不在授权范围 | OSI 认证的协议（MIT、GPL 等）按定义不能限制使用领域，挡不住别人上架；PolyForm Noncommercial 对免费克隆是否算「商业目的」不明确 |
| 部署目标 | **iOS 26.0**（现为 27.0） | Liquid Glass 是 iOS 26 的 API；工程唯一的 iOS 27 依赖是 `AVAudioSession` 的两个新通知，可做回退 |
| 设备 | iPhone only（`TARGETED_DEVICE_FAMILY = 1`） | 不做 iPad 适配 |
| 语言 | 开发语言 zh-Hans；提供 zh-Hans / en | 现有文案全是中文字面量，直接作为源文本 |
| 名称 | 桌面名 `Moff` 不变；商店名按地区填：zh-Hans「Moff · 本地音乐播放器」，en「Moff · Offline Music Player」（候选） | 「Moff」在商店已被占用；商店名须全局唯一、≤ 30 字符。桌面名（`CFBundleDisplayName`）与商店名是两个独立字段 |
| Bundle ID | `com.mylo.moff` 不变 | 改了就是另一个 App |
| 外观 | 跟随系统 | 是否提供浅色 / 深色三选一见 §4 |
| 备份 | `Music/`、`library.json`、`Artwork/` 全部排除出备份；恢复备份 = 空曲库 | 否则换机恢复后记录全在、文件全不在，整个曲库变「缺失」。`isExcludedFromBackup` 排除的是所有备份，包括电脑上的 Finder 备份 |
| 加密合规 | `ITSAppUsesNonExemptEncryption = NO` | 只用 CryptoKit 做 SHA-256 文件去重，属豁免 |

## 3. 上架前清单（1.0）

### 3.1 代码

- [x] 部署目标 27.0 → 26.0。`moff/Services/NowPlayingCoordinator.swift:44-47` 的 `AVAudioSession.didBecomeInactive` / `.resumptionRecommendation` 是 `@available(iOS 27, *)`，加 `if #available(iOS 27, *)`；iOS 26 回退到 `AVAudioSession.interruptionNotification`（`.began` 记住并暂停，`.ended` 且 `shouldResume` 恢复）。除 `glassEffect`（26.0）外，其余 API 不高于 iOS 18。改完在 iOS 26 模拟器跑一遍。
- [x] `moff/Stores/LibraryStore.swift`：删 `backfillMetadata()`。它只为开发早期不读标签的记录补 duration，公开后不存在这种数据。
- [x] `moff/Stores/LibraryStore.swift:223` 写盘失败的 `print` → `os.Logger`（subsystem = bundle id）。
- [x] 备份策略落地：`moff/Services/MusicImporter.swift:72` 已排除 `Music/`；给 `library.json` 和 `Artwork/` 补 `isExcludedFromBackup = true`。
- [x] `moff/Views/LibraryView.swift:77-97` 顶栏把状态栏写死为 62、总高 106，只在灵动岛机型成立。改为由安全区决定，并在非灵动岛机型（SE / 16e）验证。
- [ ] 缺失检测：`moff/Models/Track.swift:15` 的 `isMissing` 目前没有任何赋值处。启动时按文件是否存在标记，设置页提供「移除已丢失的歌曲」（仅 n > 0 显示）。作为备份策略的安全网，可放到 1.1。
- [ ] 设置页注释去掉「签名到期」（随 §4 一起改）。

### 3.2 工程配置

- [x] 删 macOS 模板遗留：`ENABLE_APP_SANDBOX`、`ENABLE_USER_SELECTED_FILES`、`REGISTER_APP_GROUPS`。在 Xcode 的 Signing & Capabilities 里关，不手改工程文件。
- [x] 根 `Info.plist` 加 `ITSAppUsesNonExemptEncryption = NO`（没有对应的 `INFOPLIST_KEY_` 构建设置）。
- [x] 共享 scheme（Product → Scheme → Manage Schemes → Shared）。仓库公开后别人 clone 下来才有 scheme。
- [ ] 开发者账号换成付费 Team 后改 `DEVELOPMENT_TEAM`。
- [ ] 可选：深色 / 着色图标变体（`AppIcon.appiconset` 现在只有 universal 一个槽位）、启动屏（现在是空白）。

### 3.3 本地化

- [ ] 工程开发语言 en → zh-Hans。`SWIFT_EMIT_LOC_STRINGS` 已开，Xcode 会把字面量抽成 String Catalog，只需补 en。
- [ ] `moff/Models/Library.swift:5` 的 `SortKey.locale` 写死 `zh_CN` → `Locale.autoupdatingCurrent`。
- [ ] `moff/Services/MetadataReader.swift:18-19` 的 `"未知歌手"` / `"未知专辑"` 会写进 `library.json`。待决定：存 `nil`、显示时按语言回退（推荐，需兼容旧数据的解码）vs 维持现状。
- [ ] en 布局走查（英文更长）。
- [ ] 真机确认系统文案（搜索框「取消」、编辑菜单、文件选择器按钮）的语言。
- [ ] 商店元数据 zh-Hans + en 各一份。

### 3.4 文档与仓库

- [x] README 重写为面向公众：是什么、截图、构建步骤、License。去掉自签装机段落；「Swift 6」改为「Swift 5 语言模式 / Xcode 27」；「iOS 27.0 及以上」改为 26.0；删除已过时的已知问题。
- [x] `HANDOFF.md` 脱敏：删设备 UDID、设备名，绝对路径改 `~/`；删「自签 7 天」等开发期叙述，或降级为一段备忘。
- [x] `demo/prd.html` 标注「v1 冻结，与 App 现状以代码为准」，或同步齿轮入口、导入胶囊等差异。
- [x] **删 `demo/covers/`**（17 张商业专辑封面）。公开仓库等于分发。原型有 `onerror` 回退（色块 + 缩写），删掉后仍可看。要同时清历史：`git filter-repo --invert-paths --path demo/covers`；远程仓库删除重建，不要只 force-push（GitHub 不会立刻清理旧对象）。PRD 第 397、523 行的封面声明同步改。
- [x] 加 LICENSE。
- [ ] 商店截图自己截，不用示例封面。

### 3.5 商店

- [ ] App Store Connect：名称（按地区）、副标题（≤ 30 字符）、分类 Music、4+、价格、隐私「Data Not Collected」、支持 URL、隐私政策 URL（必需，可以是仓库里的一页）。
- [ ] 截图按 App Store Connect 当前列出的必需尺寸。
- [ ] 审核备注说明：音频文件来自用户自己的「文件」App，`UIBackgroundModes = audio` 用于后台播放。

## 4. 设置页

现状（`moff/Views/LibraryPages.swift` 的 `SettingsPage`）：只有「导入音乐」一行。

目标结构：

1. **导入音乐**（已有）
2. **iCloud 备份曲库** 开关，默认关。实现 = 切换 `Music/`、`library.json`、`Artwork/` 三处的 `isExcludedFromBackup`。— 1.1
3. **外观**：跟随系统（现状）。是否提供「跟随系统 / 浅色 / 深色」待定。
4. **关于 Moff**：图标、衬线 Moff、版本（`CFBundleShortVersionString` + `CFBundleVersion`）、「反馈与建议」（公开后直接链 GitHub Issues）、「隐私说明」一句话：所有数据留在本机，不收集。
5. **移除已丢失的歌曲**（n > 0 才显示）— 1.1
6. `#if DEBUG` 专属：签名到期提示，上架版不显示。

不做：评分弹窗、第三方许可页、清空曲库、EQ / 播放开关。

## 5. 暂不做 / 待考虑

- 跨设备同步（iCloud Drive / CloudKit）。
- 分享面板「用 Moff 打开」导入（公开用户常见期待；需注册文档类型 + `onOpenURL`）。
- 外观三选一（见 §4）。
- 歌单（PRD 标 v1.5 再议）。
- iPad、歌词、EQ。

## 6. 顺序

1. 工程配置 + 代码小改（§3.1、§3.2）
2. 备份策略（§3.1 第 4 项）
3. 文档与仓库（§3.4）
4. 本地化（§3.3）
5. 设置页（§4）
6. 商店提交（§3.5）
