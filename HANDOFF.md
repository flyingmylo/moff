# moff · 交接文档

> 写于 2026-12-07，供新会话接手。本文档是上一会话（需求澄清 → 技术方案 → 设计原型 → 工程创建）的完整结论记录。
> 新会话请先通读本文，再看原型 `demo/prd.html`（项目根目录下），然后从 §8「下一步」开始。

## 0. 一分钟摘要

- **目标**：做一个**只给用户自己用**的 iOS 离线音乐播放器，装到用户的 iPhone 17 Pro Max（iOS 27.0）上。不上架、不登录、无服务端。
- **状态**：需求、技术方案、设计基线全部定稿；Xcode 工程刚建好（`/Users/Mylo/Desktop/playground/moff`，还是默认模板，**尚未配置、尚未在真机运行**）。
- **下一步**：配置工程（改名/Bundle ID/部署目标/Team）→ 里程碑 1：手机上真的能播一首歌的播放页 → 按 §7 六步推进。
- **设计基线**：`demo/prd.html`（项目根目录下，单文件 HTML，含可交互原型 + PRD；原在 `/Users/Mylo/supernova/moff/demo/`，2026-12-07 已整体移入）。用户已接受此基线，**不要再主动做结构性重设计**（见 §2 教训）。

## 1. 用户画像与协作规则（最重要，先读）

- 全程**简体中文**。
- 用户是**前端开发工程师**（熟悉 React/TypeScript），**零 Swift / iOS 经验**，Xcode 也是第一次用。解释 iOS 概念时可用前端类比。
- 工作方式：**所有事项先定再做**；**任何写操作（改文件、git 提交）前必须明确确认**，方案被认可 ≠ 授权提交，提交要单独确认；**一次只问一个问题**；小步改动；只改被要求的部分，发现无关问题只提一句。
- 审美与性格：完美主义、克制、喜欢隐喻与文学性、不喜欢复杂；听英伦摇滚、电子、朋克、emo、古典；MBTI 自述 INFJ。对「像苹果原生」「普通」「没有设计感」敏感，但**更讨厌为了个性而牺牲可读性**（见 §2）。
- 用户回答很简短（"1"、"对"、"改"），提问要给可选项并标明推荐项。
- 工具：本会话用的 `ask_user` 结构化提问在新会话可能不可用，可用文字提问替代，保持"一次一个、带推荐项"。

## 2. 设计上的教训（避免重蹈）

- 原型经历三版：v2（封面架 + 分类入口 + 缩略图列表 + 封面播放页）被评"普通、像苹果原生、没有设计感"；随后做了「碑文」版（纯文字列表、竖向进度、封面默认隐藏）被评"一般"；再做「唱片是书」书架版（竖排书脊、目录式列表）被评**"太丑了，封面也看不到完整的专辑名字，直接是负面优化"**。
- 结论：用户要的是**完整封面 + 可读专辑名 + 克制的排版**；"眼前一亮"只能在当前结构上**做加法**，不能靠删封面、改常规布局来实现。用户最终选择"以当前基线定稿，进入开发"，"眼前一亮"留到真机上用真实曲库再调。
- 用户主动要求的改动：去掉底部「曲库/搜索」标签栏，改为右上角放大镜 + 「…」菜单；曲库页去掉「最近播放」入口行（保留封面架，点封面进专辑）；accent 最终只保留**苔绿**（曾试锈红 `#B4553A`、冷青、克莱因蓝，均弃用）。
- 被否决的两版备份在 `/tmp/moff-alt/`（`prd-book.html`、`prd-stele.html`），重启会丢，**不需要恢复**。

## 3. 已定决策

### 3.1 产品范围（v1）
- 做：从系统「文件」App 导入本地音乐（App 内 `.fileImporter`，可选文件或文件夹）；播放/暂停/上下首/进度拖动；后台播放、锁屏与控制中心控制；按歌曲/歌手/专辑浏览 + 基础搜索；最近播放、收藏；播放队列面板。
- 不做：登录、服务端、在线流媒体；加密格式（.ncm/.qmc）；APE 等小众格式；歌词、均衡器、可视化；iPad 专项适配；Android；**歌单**（用户明确 v1 只做"队列面板"，歌单留到 v1.5 再议）；**直拖通道**（UIFileSharingEnabled 那套）用户选择"先不做"。
- 支持格式：MP3 / M4A(AAC) / WAV / FLAC。
- 分发：仅自用，免费 Apple ID 自签（用户已知并接受：**每 7 天过期需连 Mac 重装，数据不丢；每设备最多 3 个自签 App；每 7 天最多注册 10 个 App ID**）。

### 3.2 命名
- 工程名 / Product Name：`moff`；Bundle ID：`com.mylo.moff`（曾考虑 com.moff.moff，最终定此）。**定了别改**：改 Bundle ID 等于另一个 App，数据不跟随。

### 3.3 技术选型
- 原生 **Swift + SwiftUI**，零第三方依赖，仅真机开发。
- 架构三层：
  - **Views**（SwiftUI）
  - **Stores**（`@MainActor @Observable`）：`LibraryStore`（曲库/收藏/最近/导入调度）、`PlayerStore`（封装单个 `AVPlayer`、自管播放队列、进度）
  - **Services**：`MetadataReader`（读标签/时长/封面）、`FileHasher`（流式 SHA-256）、`NowPlayingCoordinator`（`AVAudioSession`、中断/拔耳机、锁屏与控制中心）
- 关键决策：单个 `AVPlayer` + 自管队列（不用 AVQueuePlayer / AVAudioEngine）；曲库存 **JSON**（Codable，原子写），不用 SwiftData；`Track.id` = 文件内容 SHA-256（去重；改名/移动后收藏与播放次数不丢；仅新增或变化时才哈希）；元数据按 `commonKey` 取；入库时用 ImageIO 降采样出缩略图，列表只加载缩略图；锁屏手动接 `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter`（备选 `MPNowPlayingSession.automaticallyPublishesNowPlayingInfo`）；阻塞操作用 `@concurrent` / `Task.detached`。
- 部署目标 **iOS 27.0**，**iPhone only**（device family 1）。

### 3.4 数据与存储
- `Track` 字段：`id, path(相对 Documents), title, artist, album, trackNumber?, duration, artwork?, bytes, modifiedAt, isMissing=false, isFavorite=false, playCount=0, lastPlayedAt?`。
- 歌手/专辑由 `[Track]` 分组算出；多歌手标签（如 "马友友,Ennio Morricone,Roma Sinfonietta"）**整体归为一个歌手，不拆分**；最近播放按 `lastPlayedAt` 倒序；收藏页按曲名排序（已定：Track 只存 `isFavorite`，不记收藏时间）；搜索用 `localizedStandardContains`；排序键剥离开头标点后 `localeCompare`（原型做法）；缺标签回退：文件名 / "未知歌手" / "未知专辑"。
- 存储布局：`Documents/Music/`（音频，设为不备份到 iCloud）；`Application Support/library.json`；`Application Support/Artwork/`（封面原图 + 缩略图，按图片内容哈希去重）。
- 导入：拷入 `Documents/Music/` 并保留文件夹层级；重复 = 内容哈希相同则跳过并计数；支持一次选多个文件或整个文件夹。

### 3.5 设计系统（基线数值，来自原型）
- 明暗跟随系统；底色/文字/次级/分割线用**自定义色表**：
  - 深色：底 `#141618`（近黑冷灰，不用纯黑）、主文字 `#E6E4DF`、次级文字 `#8B929B`、分割线/非激活图标 `#6B7280`（alpha .55）、accent **`#76A67E`**（苔绿，对底 6.5:1）、菜单底 `#2A2B2E`。
  - 浅色：底 `#F2F2F2`、主文字 `#1C1C1E`、次级 `#60666E`、分割线 `#6B7280`（alpha .32）、accent **`#3F7A4E`**（对底 4.6:1）、菜单底 `#FFFFFF`。
  - 意象：孤寂、空旷的抽象氛围（不指地貌）；不用灰褐、锈红、蓝紫渐变；accent 面积 ≤10%。
- 字体：曲名/大标题用系统衬线 **New York**（`.serif` / `Font.system(.largeTitle, design: .serif)`），其余 **SF Pro**。曲库大标题 34/600 衬线；导航内联标题 17/600 sans；列表曲名 17 衬线 + 歌手·专辑 13 sans 次级灰 + 右侧时长；行高 64；缩略图 44px、2px 圆角（播放页封面直角）；曲名最多两行省略。
- 形状：圆角极小或直角；线性图标 1.5px stroke；无大圆按钮；动效少、短、无弹性。
- 页面与交互：
  - **无标签栏**。曲库是唯一根页面：右上角 44px 放大镜（推入搜索页）+ 「…」菜单（导入音乐 / 设置）；内容自上而下 = 大标题「曲库」+ 统计「n 首 · 时长」→「最近播放」区块（标题整行可点进最近播放列表，不带计数；下方封面架 112px 格，点封面进专辑；无记录时整块隐藏）→ 入口行顺序 **专辑 n 张 → 歌曲 n 首 → 收藏 n 首 → 歌手 n 位**（2026-12-07 用户定：标题置顶、入口行统一带单位，与原型顺序不同）。
  - 列表页：衬线大标题 + 统计，滚走后收成内联标题（SF Pro）；返回按钮标签 = 上一页标题；点行即播，**以当时所在列表为播放队列**；左滑露出 84px「收藏/取消收藏」；正在播放曲名标 accent。最近播放页按 今天 / 昨天 / 本周 / 更早 分组。
  - 详情页（歌手/专辑）：衬线大标题（可两行）+ 统计；专辑页 = 大封面 + 专辑名 + 歌手 + 「歌曲」列表（按序号排序，有缩略图）；歌手页 = 「专辑」横排小封面 + 「歌曲」纯文字列表。
  - 迷你播放器：底部 94px（含 34px 安全区），40px 小封面 + 衬线曲名 + 歌手 + 上一首/播放暂停/下一首，顶边 1pt accent 进度线；点其余区域进入播放页；无当前曲时隐藏。
  - 播放页：全屏覆盖，顶部收起柄 + "正在播放 · 来源"，**下滑 >110px 收起**；封面宽 84% 居中（原型坐标：封面 y 129–499，曲名 525–581，进度 711–763，主控制 781–845，次级 869–905，屏高 956）；曲名衬线 22/28 两行省略，紧贴封面；歌手 · 专辑 15 次级灰；细进度线 2px，拖动时才显示圆点，左右时间；主控制一行 ⏮ ⏯ ⏭ 线性图标；次级一行 随机 / 循环 / 队列 / 收藏（开启或已收藏标 accent）。
  - 队列面板：底部弹层，最高 76%；「正在播放 / 接下来 · n 首 / 已播放 · n 首（淡显）」三段；行可左滑「移除」（只动队列不动曲库；移除当前曲则切下一首）；点行切歌；随机开启时按随机顺序显示；拖动排序不做。
  - 设置页（后续阶段）：关于 moff / 版本 / 签名 7 天到期提示 / 清理缺失文件记录。搜索页也是后续阶段（PRD 标 v2 = 后续阶段，不是不做）。
  - 导入流程：入口 = 「…」→ 导入音乐，或空曲库页中央「还没有音乐」+「从「文件」导入」+ 小字「支持 MP3 / M4A / WAV / FLAC」→ 系统选择器（多选，选文件夹 = 整个）→ 回曲库，大标题下一行「正在导入 23 / 128」+ accent 细进度线，期间可操作，每首入库即出现 → 完成弹小卡片「导入完成：已添加 n / 跳过 n（重复）/ 失败 n（列原因）」。
  - 不做：自创手势、长按快进、摇一摇、可视化、封面取色/模糊背景。
- 原型里的示例曲库（20 首虚构数据）与 17 张封面（`demo/covers/`，来自 iTunes Search API，480px JPEG，约 1.1 MB）仅供演示，不属于 App 资源。

## 4. 设计原型与 PRD

- 文件：`/Users/Mylo/Desktop/playground/moff/demo/prd.html`（单文件 vanilla HTML/CSS/JS，零依赖）。Mac 上双击或 `open` 即可；顶部可切换 原型 / PRD 与 明 / 暗。
- 手机上看：在 `demo/` 目录起 `python3 -m http.server 8000`，iPhone 同一 Wi‑Fi 下 Safari 访问 `http://<Mac IP>:8000/prd.html`。
- PRD 页含 8 节：定义、范围、已定决策、视觉规范、页面清单（v1/v2 标注）、数据模型、实施顺序、待定与取舍。以本文档为准，原型仅作视觉与交互参照。
- 演示用 HTTP 服务曾跑在 `127.0.0.1:8765`（`python3 -m http.server` 于 demo 目录），新会话需要时自行重启。
- `/Users/Mylo/supernova/moff-prototype/`（Moff.html、app.js 等）**不是本会话产物、与本项目无关**，勿混用。

## 5. 本机核查过的事实（2026-12-06 实测）

### 环境
- macOS 26.6；Xcode 27.2（`xcrun --show-sdk-platform-version --sdk iphoneos` = 27.2；Swift 编译器 6.4.2，但新工程为 **Swift 5 语言模式**）。
- **iOS 模拟器运行时未安装**（`xcrun simctl list runtimes` 为空）；真机开发不受影响。
- iPhone 17 Pro Max，iOS **27.0** → 工程**部署目标必须手动改成 27.0**（SDK 默认 27.2 会装不上）。
- 真机首次运行需：设置 → 隐私与安全性 → **开发者模式**；若提示不受信任的开发者：设置 → 通用 → VPN 与设备管理 → 信任。
- 测试素材：`/Users/Mylo/supernova/Brian DePalma Suite：Death Theme from ＂The Untouchables＂ - 马友友,Ennio Morricone,Roma Sinfonietta.flac`（33.3 MB，同目录有同名 `.ncm`）。

### AVFoundation 与 FLAC
- `AVURLAsset.isPlayable` = true；`duration` = 190.43 s；音轨 `mediaSubType 'flac'`，44.1 kHz 双声道；`AVAudioFile(forReading:)` 可开。
- **`asset.commonMetadata` 为空**；`asset.metadata` 有 7 项，`keySpace = "vorb"` 且带 `commonKey`（`.title` / `.artist` / `.albumName` / `.artwork`），identifier 形如 `vorb/TITLE` → 读元数据要遍历 `asset.metadata` 按 `commonKey` 匹配。
- 内嵌封面 348 KB 原始 JPEG（`ff d8 ff e0`）→ 列表必须用降采样缩略图。
- 脚本细节：`(m.key as? String) ?? "-"` 可编译，`m.key?.description` 不行。
- `AudioToolbox/AudioFile.h` 有 `kAudioFileFLACType = 'flac'`；iOS 11 起系统支持 FLAC 解码。

### UTType
- `UTType(filenameExtension: "flac")` → `org.xiph.flac`，conforms `.audio`；mp3 → `public.mp3`；m4a → `com.apple.m4a-audio`；wav → `com.microsoft.waveform-audio`；均 conforms `.audio`。
- `UTType.mpeg4Audio` = `public.mpeg-4-audio`；`UTType.folder` = `public.folder`；**`UTType.appleM4A` 不存在**，用 `UTType(filenameExtension: "m4a")`。

### MediaPlayer / SwiftUI
- `MediaPlayer.framework/Headers`：`MPNowPlayingInfoCenter.h`、`MPRemoteCommandCenter.h`、`MPNowPlayingSession.h`（iOS 16+）。`MPNowPlayingSession(players:)`，`automaticallyPublishesNowPlayingInfo` 为 YES 时不能再用 nowPlayingInfoCenter，信息通过 `AVPlayerItem.nowPlayingInfo` 设置。
- `tabViewBottomAccessory(isEnabled:content:)` 存在于 iOS 27.2 SDK（当前设计无标签栏，暂不用）。

### Xcode 27.2 工程模板默认值
- 旧式 `.xcodeproj/project.pbxproj` 模板：`/Applications/Xcode.app/Contents/Developer/Library/Xcode/Templates/Project Templates/Base/Base_ProjectSettings.xctemplate/TemplateInfo.plist:192-197`：`SWIFT_VERSION = 5.0`、`SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`、`SWIFT_APPROACHABLE_CONCURRENCY = YES`。
- 含义：每个文件需显式 `import` 用到的成员所在框架（MemberImportVisibility）；普通 `Task {}` 继承调用处 actor 上下文，阻塞操作需 `@concurrent` 或 `Task.detached`。
- **Xcode 27 新建工程不再有填表单**：选模板后直接开一个 "Untitled Project" 文档（存于 `~/Library/Developer/Xcode/UntitledProjects/`），用 File → Save… 命名保存。新工程使用 **JSON 格式 `moff.xcodeproj/project.xcproj`**（不是 pbxproj），本工程还带 `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`。
- 新工程默认：`SUPPORTED_PLATFORMS = iphoneos iphonesimulator macosx xros xrsimulator`、`TARGETED_DEVICE_FAMILY = 1,2,7`、`IPHONEOS_DEPLOYMENT_TARGET = 27.2`、`PRODUCT_BUNDLE_IDENTIFIER = devplaceholder.$(PROJECT_UNIQUE_VALUE:identifier).$(PRODUCT_NAME:rfc1034identifier)`、源码含 `import Playgrounds` 与 `#Playground {}`。

### 性能参考（Mac 实测，CryptoKit SHA-256 + FileHandle 1 MiB 分块）
- 33.3 MB 文件哈希 21–28 ms；读 `asset.metadata` 17 ms。iPhone 会慢一些，但仍应在后台任务执行。

## 6. 当前工程状态（2026-12-07 10:07 核查）

- 路径：`/Users/Mylo/Desktop/playground/moff`（用户选择放这里，不在 supernova 下）。已 `git init`，1 个提交 "Initial Commit"；**无 `.gitignore`**，`.DS_Store` 与 `xcuserdata` 被纳入版本库（待清理，需用户确认）。
- 结构：`moff.xcodeproj/project.xcproj`（JSON）、`moff/Assets.xcassets`（AccentColor）、`moff/MyApp.swift`（`struct MyApp: App`）、`moff/ContentView.swift`（`import Playgrounds`、`#Playground { _ = 1 + 2 }`）。
- 目标名 `moff`，但以下尚未改：Bundle ID（占位符）、`DEVELOPMENT_TEAM`（未设）、部署目标 27.2、平台含 macOS/visionOS、device family 含 iPad/visionOS、Playgrounds 代码。
- 尚未在真机运行；用户的 Apple ID 是否已登录 Xcode（Settings → Accounts）未确认。

## 7. 实施顺序（已确认）

1. **里程碑 1 · 播放页最小版**：App 内置一首歌（可先用上面那首 FLAC 的片段或任意 MP3），`PlayerStore` + `AVPlayer` 播放/暂停/上下首/进度拖动；播放页 = 封面 + 曲名 + 歌手 + 细进度线 + 控制；手机上能出声。验收：真机运行、声音正常、播放页与原型一致。
2. 哈希 / 导入 / `library.json`：`.fileImporter` 多选 → 拷入 `Documents/Music/` → SHA-256 → 去重 → 写 JSON；导入进度与完成卡片按 §3.5。
3. 元数据 + 曲库页：`MetadataReader` 读标签/时长/封面（按 `commonKey`），ImageIO 缩略图；曲库页（封面架 + 入口行）、歌曲/专辑/歌手/收藏页。
4. 队列 + 进度 + 迷你播放器 + 队列面板。
5. 后台与锁屏：Background Modes Audio、`AVAudioSession` playback、`MPNowPlayingInfoCenter` + `MPRemoteCommandCenter`、中断与拔耳机处理。
6. 搜索页 / 最近播放 / 收藏 / 空状态打磨，常驻自用。
- 每步一个提交（提交前需用户确认）。

## 8. 下一步（新会话立即待办）

1. 向用户简短报到，确认是否继续按本文档推进。
2. **配置工程**（改文件前先征得确认）：
   - `moff.xcodeproj/project.xcproj`：`PRODUCT_BUNDLE_IDENTIFIER` → `com.mylo.moff`；项目级 `IPHONEOS_DEPLOYMENT_TARGET` → `27.0`；`SUPPORTED_PLATFORMS` → `iphoneos iphonesimulator`；`TARGETED_DEVICE_FAMILY` → `1`；视情况加 `.gitignore`（`.DS_Store`、`xcuserdata/`、`DerivedData/`）。
   - 源码：`MyApp.swift` 的 `MyApp` → `Moff`（文件名同步）；`ContentView.swift` 删除 `import Playgrounds` 与 `#Playground {}`。
   - Team：用户在 Xcode 中选 target → Signing & Capabilities → Team 选 Personal Team（需先在 Xcode → Settings → Accounts 登录 Apple ID）。`DEVELOPMENT_TEAM` 可由用户选中后自动写入；若想代填，可用 `security find-identity -v -p codesigning` 查 "Apple Development: … (TEAMID)"。
   - 验证：`xcodebuild -list -project moff.xcodeproj` 与 `xcodebuild build` 通过（无模拟器运行时，只能 `-destination generic/platform=iOS` 或真机）。
3. 进入里程碑 1（§7 第 1 步）。给用户的解释用前端类比（`body` ≈ 纯 render，`@State` ≈ useState，`@Observable` + `.environment()` ≈ store/Context，`.task {}` ≈ useEffect，`Identifiable` ≈ key，`protocol` ≈ interface）。

## 9. 已知坑

- 部署目标 27.2 → 27.0 不改则真机选不了。
- 改 Bundle ID = 另一个 App；且每 7 天最多注册 10 个 App ID，别反复改。
- 自签 App 每 7 天过期，需连 Mac 重装（数据不丢）。
- MemberImportVisibility：每个文件显式 import 所用框架。
- `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`：默认主线程隔离，重活要显式 `@concurrent` / `Task.detached`。
- `.fileImporter` 返回的 security-scoped URL 仅当次有效，须在授权作用域内立即拷贝。
- 后台播放需 Background Modes（Audio）+ `AVAudioSession` category `.playback`，缺一则锁屏/后台停播。
- `Documents/Music/` 要设 `isExcludedFromBackup`，否则 iCloud 备份整库音频。
- 中文衬线（宋体回退）小字在深底可能发虚，需真机验证；accent 用作 17px 小字时对比度偏低（苔绿 6.5:1 尚可）。
- `xcodebuild` 在无模拟器运行时下不能 build 给模拟器。
- 教程（100 Days of SwiftUI 等）基于旧版 Xcode，新建工程流程与新 `.xcproj` 格式可能对不上，以本机实际为准。

## 10. 参考资料

- Apple Develop in Swift Tutorials：https://developer.apple.com/tutorials/develop-in-swift-tutorials
- 100 Days of SwiftUI：https://www.hackingwithswift.com/100/swiftui（前 15 天 Swift 语言，其后项目）
- 开发者模式：https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device
- 免费账号限制：https://developer.apple.com/help/account/basics/about-your-developer-account/ （第三方转述：expo.dev/blog/apple-developer-program-explained-free-vs-paid）
- iOS SDK 路径：`/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS27.2.sdk`

## 11. 未决事项

- 「眼前一亮」的设计方向未定（用户已接受先按基线开工，真机上再调）。
- 用户是否已登录 Apple ID / 是否已开启开发者模式：未确认。
- `.gitignore` 与误提交的 `.DS_Store`、`xcuserdata`：待用户确认后清理。
- 歌单功能：v1.5 再议。

## 12. 开放目标

- 做出 iOS 离线音乐播放器 moff 并装到用户自己的 iPhone 上（原始目标）。
