# Moff · 交接文档

> 写于 2026-12-07，供新会话接手。本文档是上一会话（需求澄清 → 技术方案 → 设计原型 → 工程创建）的完整结论记录。
> 2026-12-07 23:15 更新：§7 六步已全部完成并在真机验收，§0 / §6 / §7 / §8 / §11 / §12 按现状重写。
> 2026-12-09 更新：目标改为 **上架 App Store + 仓库公开**，本文档按新前提脱敏（不再记录本机绝对路径与设备标识）；上架前的决定与待办统一记在 `doc/roadmap.md`，与本文冲突时以它为准。
> 2026-12-12 更新：按代码核对，修正了与现状不符的几处（搜索页已实现、iOS 27 依赖、工程状态、下一步）；队列面板拖动排序（含边缘自动滚动）已完成，细节记在 §14。
> 新会话请先通读本文，再看 `doc/roadmap.md`，再看原型 `demo/prd.html`（项目根目录下，已冻结为 v1 设计稿）。

## 0. 一分钟摘要

- **目标**：iOS 离线音乐播放器，不登录、无服务端。v1 已完成并真机验收（2026-12-07）；2026-12-09 起目标扩展为 **上架 App Store + 仓库公开**（源码以 source-available 协议公开，见 `LICENSE`）。
- **状态**：§7 六步全部完成并真机验收通过；上架前清单与顺序见 `doc/roadmap.md` §3 / §6。
- **下一步**：按 `doc/roadmap.md` §6 顺序推进（下一项是本地化）；队列面板拖动排序及边缘自动滚动已完成（见 §14）。首次播放长停顿已抓到 LLDB 内部暂停证据；有线对照明显改善，用户同意暂停排查，只保留列表按需布局和下标检查（见 §13）。
- **设计基线**：`demo/prd.html`（项目根目录下，单文件 HTML，含可交互原型 + PRD；2026-12-09 冻结为 v1 设计稿，与 App 现状不一致处以后续决定为准）。用户已接受此基线，**不要再主动做结构性重设计**（见 §2 教训）。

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
- 分发：App Store 上架（2026-12-09 定，原为仅自用、免费 Apple ID 自签）。商店元数据与账号事项见 `doc/roadmap.md` §3.5。

### 3.2 命名
- 工程名 / Product Name：`moff`；Bundle ID：`com.mylo.moff`（曾考虑 com.moff.moff，最终定此）；显示名（`INFOPLIST_KEY_CFBundleDisplayName`）：`Moff`——2026-12-08 用户定：iOS 主屏幕与设置里显示 Moff，App 内文案与文档统一写 Moff，工程名 / Bundle ID 不动。**定了别改**：改 Bundle ID 等于另一个 App，数据不跟随。

### 3.3 技术选型
- 原生 **Swift + SwiftUI**，零第三方依赖，仅真机开发。
- 架构三层：
  - **Views**（SwiftUI）
  - **Stores**（`@MainActor @Observable`）：`LibraryStore`（曲库/收藏/最近/导入调度）、`PlayerStore`（封装单个 `AVQueuePlayer` 两项窗口、自管播放队列、进度）
  - **Services**：`MusicImporter`（导入：展开选择、过滤格式、拷贝、哈希去重）、`MetadataReader`（读标签/时长/封面）、`FileHasher`（流式 SHA-256）、`NowPlayingCoordinator`（`AVAudioSession`、中断/拔耳机、锁屏与控制中心）
- 关键决策：单个 `AVQueuePlayer`（稳定态只留「当前 + 下一首」两项实现无缝衔接，并开启 `AVURLAssetPreferPreciseDurationAndTimingKey` 裁掉 FLAC 尾块静音与 MP3 Xing/LAME 填充；2026-12-12 因 Live 专辑切歌间隔从单 `AVPlayer` 迁移，仍不用 `AVAudioEngine`，详见 `doc/gapless-playback-plan.md`）+ 自管队列；曲库存 **JSON**（Codable，原子写），不用 SwiftData；`Track.id` = 文件内容 SHA-256（去重；改名/移动后收藏与播放次数不丢；仅新增或变化时才哈希）；元数据按 `commonKey` 取；入库时用 ImageIO 降采样出缩略图，列表只加载缩略图；锁屏手动接 `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter`（备选 `MPNowPlayingSession.automaticallyPublishesNowPlayingInfo`）；阻塞操作用 `@concurrent` / `Task.detached`。
- 部署目标 **iOS 26.0**（2026-12-09 从 27.0 降下来：液态玻璃是 iOS 26 API，唯一的 iOS 27 依赖在 `AVAudioSession`：新的中断通知（`didBecomeInactive` / `resumptionRecommendation`，iOS 26 回退到 `interruptionNotification`）和 `activate(options:)`（iOS 26 回退到 `setActive`），都已做 `#available` 回退），**iPhone only**（device family 1）。

### 3.4 数据与存储
- `Track` 字段：`id, path(相对 Documents), title, artist, album, trackNumber?, duration, artwork?, bytes, modifiedAt, isMissing=false, isFavorite=false, playCount=0, lastPlayedAt?`。
- 歌手/专辑由 `[Track]` 分组算出；多歌手标签（如 "马友友,Ennio Morricone,Roma Sinfonietta"）**整体归为一个歌手，不拆分**；最近播放按 `lastPlayedAt` 倒序；收藏页按曲名排序（已定：Track 只存 `isFavorite`，不记收藏时间）；搜索用 `localizedStandardContains`；排序键剥离开头标点后 `localeCompare`（原型做法）；缺标签回退：文件名 / "未知歌手" / "未知专辑"。
- 存储布局：`Documents/Music/`（音频）；`Application Support/library.json`；`Application Support/Artwork/`（封面原图，按图片内容哈希去重，缩略图在内存里降采样）。三个位置都设了 `isExcludedFromBackup`（2026-12-09 起 Application Support 根目录整个排除），恢复备份 = 空曲库。
- 导入：拷入 `Documents/Music/` 并保留文件夹层级；重复 = 内容哈希相同则跳过并计数；支持一次选多个文件或整个文件夹。

### 3.5 设计系统（基线数值，来自原型）
- 明暗跟随系统；底色/文字/次级/分割线用**自定义色表**：
  - 深色：底 `#141618`（近黑冷灰，不用纯黑）、主文字 `#E6E4DF`、次级文字 `#8B929B`、分割线/非激活图标 `#6B7280`（alpha .55）、accent **`#76A67E`**（苔绿，对底 6.5:1）。
  - 浅色：底 `#F2F2F2`、主文字 `#1C1C1E`、次级 `#60666E`、分割线 `#6B7280`（alpha .32）、accent **`#3F7A4E`**（对底 4.6:1）。
  - 意象：孤寂、空旷的抽象氛围（不指地貌）；不用灰褐、锈红、蓝紫渐变；accent 面积 ≤10%。
- 字体：曲名/大标题用系统衬线 **New York**（`.serif` / `Font.system(.largeTitle, design: .serif)`），其余 **SF Pro**。曲库大标题 34/600 衬线；导航内联标题 17/600 sans；列表曲名 17 衬线 + 歌手·专辑 13 sans 次级灰 + 右侧时长；行高 64；缩略图 44px、2px 圆角（播放页封面直角）；曲名最多两行省略；专辑页行首为序号（15 次级灰等宽、28 宽右对齐、无序号留空）且无副标题。
- 形状：圆角极小或直角；线性图标 1.5px stroke；无大圆按钮；动效少、短、无弹性。
- 页面与交互：
  - **无标签栏**。曲库是唯一根页面：右上角 44px 放大镜（推入搜索页）+ 齿轮（推入设置页；2026-12-09 改，原「…」菜单去掉）；内容自上而下 = 大标题「曲库」+ 统计「n 首 · 时长」→「最近播放」区块（标题整行可点进最近播放列表，不带计数；下方封面架 112px 格，点封面进专辑；无记录时整块隐藏）→ 入口行顺序 **专辑 n 张 → 歌曲 n 首 → 收藏 n 首 → 歌手 n 位**（2026-12-07 用户定：标题置顶、入口行统一带单位，与原型顺序不同）。
  - 列表页：衬线大标题 + 统计，滚走后收成内联标题（SF Pro）；返回按钮标签 = 上一页标题；点行即播，**以当时所在列表为播放队列**；左滑露出 84px「收藏/取消收藏」；正在播放曲名标 accent。最近播放页按 今天 / 昨天 / 本周 / 更早 分组。
  - 删除（2026-12-08 补，原规格缺口）：歌曲页与专辑页右上「编辑」进入编辑模式——行首选择圈（专辑为封面左上角）、左上「全选 / 取消全选」、左滑禁用、点行勾选不播放、迷你播放器隐藏、底部红色「删除（n 首 / n 张）」→ 居中确认卡（红色「删除」/「取消」）。删除 = 删 `Documents/Music` 文件 + 曲库记录 + 队列中对应项，封面缓存不动；正在播放的被删则同下标接续（原暂停保持暂停），删空则停止。删除条与确认卡的破坏性按钮用系统红，色表不加红。
  - 提示卡（导入失败明细 / 删除确认共用 `Views/AlertCard.swift`）：居中、液态玻璃（`glassEffect`）、270 宽、圆角 22、17 半粗标题、15 次级说明、胶囊按钮（44 高、tertiarySystemFill 底）；遮罩 25% 黑；出现 / 消失 0.22s 淡入 + 0.94 放大（删除确认 0.18s）。
  - 详情页（歌手/专辑）：衬线大标题（可两行）+ 统计；专辑页 = 大封面 + 专辑名 + 歌手 + 「播放全部」（居中一行，实心 play 14 + 15 medium accent，点击区 44 高；等同点第一首）+ 「歌曲」列表（按序号排序，行首序号、无缩略图、无副标题）；歌手页 = 「专辑」横排小封面 + 「歌曲」纯文字列表。
  - 迷你播放器：底部 94px（含 34px 安全区），40px 小封面 + 衬线曲名 + 歌手 + 上一首/播放暂停/下一首，顶边 1pt accent 进度线；点其余区域进入播放页；无当前曲时隐藏。
  - 播放页：全屏覆盖，顶部收起柄 + "正在播放 · 来源"，**下滑 >110px 收起**；封面宽 84% 居中（原型坐标：封面 y 129–499，曲名 525–581，进度 711–763，主控制 781–845，次级 869–905，屏高 956）；曲名衬线 22/28 两行省略，紧贴封面；歌手 · 专辑 15 次级灰（2026-12-09 补：歌手名、专辑名两段 accent 可点（只有文字本身可点），点了先收起播放页（easeInOut 0.35，页面从静止起步，与手势收起的快起步曲线不同）、收完再推入对应歌手页 / 专辑页；栈顶已是同一页则只收起、不重复推入）；细进度线 2px 胶囊（两端半圆；按下 0.2 s 过渡加粗到 4px、圆点 10→14px 并显示，松手 seek 后回弹，时间文字不动），左右时间；主控制一行 ⏮ ⏯ ⏭ 线性图标；次级一行 播放模式 / 队列 / 收藏（模式按钮点一下按 列表循环 → 随机循环 → 单曲循环 切换，图标上方出 1 秒文案；已收藏标 accent）。
  - 队列面板：底部弹层，最高 76%，打开时面板从底部滑入、遮罩淡入（遮罩与 transition 在 PlayerView，QueuePanelView 只有面板）；点遮罩关闭；下拉柄或标题超过 110 松手关闭、否则回弹，列表滚到顶后继续向下拖同样接管为面板下拉（2026-12-09 补：列表区并挂 DragGesture，顶部越界回弹在内容上用 visualEffect 抵消、手势中不禁滚，内容不超高时 basedOnSize 不回弹，惯性滚到顶视觉上无回弹感）；关闭走两步：先把下拉位移滑出屏幕、遮罩随之变淡（easeInOut 0.3），完成后无动画移除——从点击/拖动手势回调触发的移除 transition 真机上不生效（探针里定时触发却正常，原因未查），位移动画与播放页下滑收起同一机制，关闭期间面板不响应触摸；面板高度 = 0.76 × 整屏高（含安全区，PlayerView 量），关闭滑出距离和遮罩淡出都以它为准；柄下 / 标题下各 12，标题下 0.5pt 通栏细线仅列表滚离顶部时显示（onScrollGeometryChange）；列表底部留 34 给 Home 指示条；整个队列按原始顺序平铺、当前曲仅曲名 accent 高亮（无封面）、不分组，打开时滚到当前曲；行尾「移除」图标、不左滑（2026-12-11 改，原为左滑；只动队列不动曲库；移除当前曲则切下一首）；点行切歌；随机不重排（播放顺序在 PlayerStore 里另存，面板按 id 高亮当前曲）；拖动排序（2026-12-11 加，原不做）：手写 DragGesture，没用 iOS 27 才有的 `.reorderable()`，26 / 27 同一套代码、不用按系统版本门控（iOS 26 未实测）；按住行尾把手即拖、不用长按，被拖行跟手、中间的行让位，松手才改队列（`PlayerStore.moveInQueue`）；非随机时播放顺序跟着变、当前曲不中断，随机时只改面板顺序；拖到列表上下边缘时自动滚动（上边缘视口顶下 44pt，下边缘距屏底 64～20pt 避开 Home 条，80→520 pt/s 越靠边越快，起拖点已在边缘带时需往该方向拉超 8pt 或离开带后才武装）；VoiceOver 下不能排序。
  - 设置页（2026-12-09 最小版：只有「导入音乐」一行，`Views/LibraryPages.swift` SettingsPage；目标结构见 `doc/roadmap.md` §4）。搜索页已实现（2026-12-07 第 6 步，`SearchPage`：搜索框置顶、实时过滤、歌曲 / 专辑 / 歌手三组、无结果提示；原型里标的是后续阶段）。
  - 导入流程：入口 = 齿轮 → 设置 → 导入音乐，或空曲库页中央「还没有音乐」+「从「文件」导入」+ 小字「支持 MP3 / M4A / WAV / FLAC」→ 系统选择器（多选，选文件夹 = 整个）→ 顶部导航栏下方液态玻璃胶囊（`Views/ImportToast.swift`，盖在导航栈上每页可见，不跳页；2026-12-09 改，原为曲库页大标题下进度行 + 完成弹卡）「正在导入 23 / 128」+ accent 细进度线，期间可操作，每首入库即出现 → 完成后胶囊变「导入完成 · 已添加 n · 跳过 n（重复）· 失败 n」，无失败 3 秒自动消失，有失败停住、点按弹明细卡列原因。
  - 不做：自创手势、长按快进、摇一摇、可视化、封面取色/模糊背景。
- 原型里的示例曲库（20 首虚构数据）仅供演示，不属于 App 资源；封面用色块占位（示例封面图已移除，原型已冻结为 v1 设计稿）。

## 4. 设计原型与 PRD

- 文件：`demo/prd.html`（项目根目录下，单文件 vanilla HTML/CSS/JS，零依赖；2026-12-09 冻结为 v1 设计稿，示例封面改为色块占位）。Mac 上双击或 `open` 即可；顶部可切换 原型 / PRD 与 明 / 暗。
- 手机上看：在 `demo/` 目录起 `python3 -m http.server 8000`，iPhone 同一 Wi‑Fi 下 Safari 访问 `http://<Mac IP>:8000/prd.html`。
- PRD 页含 8 节：定义、范围、已定决策、视觉规范、页面清单（v1/v2 标注）、数据模型、实施顺序、待定与取舍。以本文档为准，原型仅作视觉与交互参照。
- 原型与 App 现状不一致的地方（右上角「…」菜单已改为齿轮、导入进度改为顶部胶囊、队列面板不分组）以后续决定为准。

## 5. 本机核查过的事实（2026-12-06 实测）

### 环境
- macOS 26.6；Xcode 27.2（`xcrun --show-sdk-platform-version --sdk iphoneos` = 27.2；Swift 编译器 6.4.2，但新工程为 **Swift 5 语言模式**）。
- iOS 27.2 模拟器运行时已安装（2026-12-09 核查；2026-12-06 时未安装）。没有 iOS 26 运行时（2026-12-11 核查），iOS 26 上的行为无法在本机模拟器验证。
- 真机 iOS 27.0。部署目标不能高于设备系统版本（SDK 默认 27.2 会装不上），现为 26.0。
- 真机首次运行需：设置 → 隐私与安全性 → **开发者模式**；若提示不受信任的开发者：设置 → 通用 → VPN 与设备管理 → 信任。
- 测试素材：任一带标签与内嵌封面的 FLAC 即可（下面的实测数据来自一张 33.3 MB 的原声带 FLAC，44.1 kHz 双声道）。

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

## 6. 当前工程状态（2026-12-09 核查；2026-12-12 更新仓库状态与源码规模）

- 仓库 `git@github.com:flyingmylo/moff.git`（**走 SSH**，HTTPS 无凭据、`gh` 未登录），分支 `main`；2026-12-12 时本地领先远程 4 个提交（队列面板系列提交，见 §14，未推送）。`.gitignore` 三行：`.DS_Store`、`xcuserdata/`、`build/`。`demo/covers` 的 17 张商业封面已用 `git filter-repo --invert-paths` 从全部历史中移除（公开仓库等于分发），远程仓库删掉重建后推送。
- 工程配置：Bundle ID `com.mylo.moff`；`DEVELOPMENT_TEAM` 为 Personal Team（上架前换成付费 Team，见 roadmap §3.2）；部署目标 iOS 26.0；平台 `iphoneos iphonesimulator`；iPhone only；根目录 `Info.plist` 含 `UIBackgroundModes = [audio]` 与 `ITSAppUsesNonExemptEncryption = false`，其余键由 `GENERATE_INFOPLIST_FILE` 生成；macOS 模板遗留的 `ENABLE_APP_SANDBOX` 等三个设置已删；共享 scheme 在 `xcshareddata/xcschemes/`。Xcode 弹「Inherit Development Team from Project Settings」推荐项可忽略。
- 设备：一台 iOS 27.0 真机（开发者模式与信任已做完）；模拟器有 iPhone 18 Pro Max（iOS 27.2，灵动岛，状态栏 62）和 iPhone 17e（刘海屏，状态栏 47，用来验证非灵动岛布局），UUID 用 `xcrun simctl list devices` 查。另有一台专门跑自动化测试的模拟器 `moff-probe`（iPhone 17e，见 §14），不装日常使用的包。模拟器「文件 → 我的 iPhone」目录在 `~/Library/Developer/CoreSimulator/Devices/<UUID>/data/Containers/Shared/AppGroup/<ID>/File Provider Storage/`，可用 `cp -c` 推入 FLAC 测试文件（A/B 两张专辑）不占空间。
- 源码 22 个 Swift 文件约 3200 行（2026-12-12）：`Models/`（Track、Library：排序 / Album / Artist / Format）、`Stores/`（LibraryStore：曲库、导入、收藏、播放记录；PlayerStore：AVQueuePlayer 两项无缝播放、队列、播放模式）、`Services/`（FileHasher、MusicImporter、MetadataReader、NowPlayingCoordinator）、`Views/`（LibraryView 根页 + 导航、LibraryPages 各列表 / 详情 / 最近播放 / 搜索页、SongList + 左滑（队列行 QueueRow 也在这里）、PlayerView、MiniPlayerView、QueuePanelView、ImportToast 导入胶囊、PageScaffold 系统导航栏页头、ArtworkView + ArtworkCache、Icons、Theme）、`Moff.swift`（App 入口，接线 store 与导航栏外观）。
- 构建验证（两个目的地都要跑，模拟器目的地曾先暴露编译错误）：
  `xcodebuild build -project moff.xcodeproj -scheme moff -destination generic/platform=iOS CODE_SIGNING_ALLOWED=NO`
  `xcodebuild build -project moff.xcodeproj -scheme moff -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO`
- 已知缺口（用户已知，未排期）：① 附加 LLDB 时首次播放有明显卡顿，已抓到首次音频库加载触发的调试器内部暂停（见 §13）；② 根页面隐藏系统导航栏，无右滑返回（推入页是系统导航栏，有）；③ 设置页只有导入音乐，其余项见 roadmap §4；④ 中文字体回退苹方，衬线仅英文数字（New York）。
- 提交习惯：中文提交信息，一步拆多个小提交，**每个提交前单独向用户确认**；用户回答常是「1」= 选推荐项。

## 7. 实施顺序（已确认，2026-12-07 六步全部完成）

每步实际拆成 2–4 个小提交，`git log --oneline` 可对上步骤编号。下面保留原始定义作为验收基准。
1. **里程碑 1 · 播放页最小版**：App 内置一首歌（可先用任意音频文件），`PlayerStore` + `AVPlayer` 播放/暂停/上下首/进度拖动；播放页 = 封面 + 曲名 + 歌手 + 细进度线 + 控制；手机上能出声。验收：真机运行、声音正常、播放页与原型一致。
2. 哈希 / 导入 / `library.json`：`.fileImporter` 多选 → 拷入 `Documents/Music/` → SHA-256 → 去重 → 写 JSON；导入进度与完成胶囊按 §3.5。
3. 元数据 + 曲库页：`MetadataReader` 读标签/时长/封面（按 `commonKey`），ImageIO 缩略图；曲库页（封面架 + 入口行）、歌曲/专辑/歌手/收藏页。
4. 队列 + 进度 + 迷你播放器 + 队列面板。
5. 后台与锁屏：Background Modes Audio、`AVAudioSession` playback、`MPNowPlayingInfoCenter` + `MPRemoteCommandCenter`、中断与拔耳机处理。
6. 搜索页 / 最近播放 / 收藏 / 空状态打磨，常驻自用。
- 每步一个提交（提交前需用户确认）。

## 8. 下一步（按优先级）

1. **上架前清单**：按 `doc/roadmap.md` §6 的顺序推进——前三项（工程配置、备份策略、文档与仓库）已完成，下一项是本地化，之后是设置页、商店；每项的勾选状态记在 roadmap。
2. **首次播放调试停顿**：LLDB 内部暂停已定位，有线对照明显改善，用户同意暂停排查（§13）。日常断点调试用有线；动画性能验收使用关闭 Debug executable 或从桌面冷启动的同一 Debug 包。
3. 可选（用户提出再做）：C 方案（暴露 App 的 Documents 给「文件」+ 启动扫描，不拷贝，foobar2000 主路径；纯增量约半天）；中文衬线字体。
4. 改动仍遵守：最小实现、小步提交、先确认再写。给用户的解释可用前端类比（`body` ≈ 纯 render，`@State` ≈ useState，`@Observable` + `.environment()` ≈ store/Context，`.task {}` ≈ useEffect，`Identifiable` ≈ key，`protocol` ≈ interface）。

## 9. 已知坑

- 部署目标不能高于设备系统版本（SDK 默认 27.2，真机 27.0；现为 26.0）。
- 改 Bundle ID = 另一个 App，上架后等于换 App，别改。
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

- 有线附加 LLDB 后首次播放仍有轻微卡顿，用户同意暂停排查；不能宣称调试状态下的掉帧已彻底消除（见 §13）。
- 设置页其余项：结构见 roadmap §4，排在本地化之后。
- 是否做 C 方案（引用 `Documents` 而不拷贝）：结论是推迟，真机导入拷贝已跑通。
- 中文衬线字体：现在中文回退苹方，与原型网页一致；要中文宋体需显式指定 Songti SC，属设计改动。
- 「眼前一亮」的设计方向：真机自用期再调。
- 歌单功能：v1.5 再议。

## 12. 开放目标

- v1 目标已达成：Moff 六步全部完成并真机验收（2026-12-07）。
- 2026-12-09 起新目标：上架 App Store + 仓库公开，剩余事项见 `doc/roadmap.md` §6。首次播放调试停顿暂不继续排查。
- 2026-12-11 起插入的自用改进「队列面板拖动排序（含拖到上下边缘自动滚动）」已于 2026-12-12 完成，见 §14。

## 13. 首次播放卡顿诊断与修正（2026-12-08）

- 初次诊断从曲库根页自动点播，发现约 20–28 ms 主线程间隔，Time Profiler 栈集中于 SwiftUI 图更新、文字测量、字体加载与中文字体回退。禁用音频/锁屏发布、封面后仍有同类停顿。该路径没有覆盖用户从列表页手动点击、Cmd+R 调试运行的完整情况。
- 第一版曾新增 PlayerPresentationGate，在屏外布局后用 CADisplayLink 等两次回调再展开。自动测试约 36 ms 后触发展开，但用户实测反馈等待接近一秒、体验更差。**该方案已删除**；屏外布局和帧回调不能作为展开的可靠及时触发条件。一秒延迟的精确原因未抓到实际调用栈，不应声称已证明。
- 当前恢复 `setQueue` 后立即 `openPlayer`，无定时器、帧回调或额外异步展开请求。按用户确认，撤回收益未经独立验证的迷你播放器常驻及两处非空文字提前布局；迷你播放器恢复仅在有当前歌曲且未编辑时创建。完整播放页保持原有屏外常驻结构。点歌入口保留下标检查。
- `SongList` 从 VStack 改为 LazyVStack，避免一次创建整表包含横向 ScrollView 的歌曲行。真机 Debug 从歌曲页自动点播：常规 VStack 首次主线程采样间隔约 61.5 ms；LazyVStack 对照约 29.8 ms（第二次约 21.1 ms）。点歌到展开状态设置约 2.5 ms。结果有系统调度和缓存误差，不能作为精确函数耗时或完全消除可见掉帧的证明。
- 用户视频：19.202–19.885 秒播放页停在展开中途，约 0.68 秒；第二、三次展开约 0.33 秒且连续。相同 Debug 包从桌面冷启动正常，关闭 Run → Info → Debug executable 正常，重新启用即复现。
- 单独关闭 Thread Performance Checker、Main Thread Checker、Debug XPC services、Enable user interface debugging 均无效；均已恢复。
- 2026-12-08 最新复现抓到 LLDB 内部暂停。日志 `/private/tmp/moff-firstplay-lldb.log`、`/private/tmp/moff-firstplay-remote.log`：首次加载 `libEmbeddedSystemAUs.dylib`、`libAudioDSP.dylib`、`AudioCodecs` 分别触发 7、7、2 次 stop，恢复普通全线程运行前分别经历约 722.8、512.9、131.1 ms。期间远程命令为多次 `vCont;s:<工作线程>`，而非恢复全进程的 `c`；主线程 PC 始终停在 `mach_msg2_trap + 8`。
- 已用设备本地符号核对首个 stop PC `0x19e12f5c8` = dyld 的 `lldb_image_notifier`。LLDB 明确记录 `suppressing state stopped ... should_broadcast == false`，因此 Xcode UI 不显示命中断点，但应用确实被内部调试流程暂停。首次音频库加载是触发点，长停顿来自 LLDB 处理暂停及逐线程步进；布局优化或把音频工作放到后台不能消除这种进程暂停。
- 上述时长来自带日志的另一次复现，日志本身可能改变耗时，不等同于录屏的精确时间。用户关闭手机 Wi-Fi 并改用有线后，反馈不再有原先约 0.7 秒的明显停顿，但仍能看到轻微卡顿。该对照支持无线通信放大调试停顿；没有证明剩余卡顿的组成，也不应宣称网络是唯一原因、正在下载符号或特定版本 Xcode 存在已知缺陷。
- 临时 Scheme LLDB Init File 已清空，诊断运行已 Stop，Debug executable 保持开启。未新增启动音频预热、私有库加载或展开等待等代码。用户同意暂停排查：断点调试用有线，动画验收脱离调试器；若桌面冷启动也出现明显卡顿，再按实际调用栈排查。
- 诊断代码只在 `/private/tmp/moff-firstplay-diagnostic`，不进入仓库。歌曲页对照 `/private/tmp/moff-firstplay-immediate.log`、`/private/tmp/moff-firstplay-lazy.log`；自动播放会更新测试曲目的播放次数和最近播放。

## 14. 队列面板拖动排序（2026-12-11 – 2026-12-12，已完成）

用户在上架准备途中插入的自用改进，不在 roadmap 里；原规格「拖动排序不做」已作废。

### 需求（用户已确认）

- 队列面板行去掉左滑，行尾两个图标：「移除」（×，只从队列移除，不动曲库）和拖动把手（≡）。按住把手即拖、不用长按；被拖行跟手，中间的行让位，拖到列表上下边缘时自动滚动，松手才改队列。
- 只改队列顺序。非随机时播放顺序跟着变、当前曲不中断；随机时只改面板顺序，不影响实际播放顺序。
- 只动队列面板，曲库列表行不变。不用 iOS 27 才有的 `.reorderable()`，iOS 26 / 27 同一套代码、不按系统版本门控。

### 已完成（截至 2026-12-12，本地未推送）

- `1530a9e` 去左滑，行尾放「移除」图标：`SongList.swift` 拆出 `RowContent`（曲库行和队列行共用的行内容）和 `QueueRow`；删掉已无调用方的移除左滑。
- `33530b1` 把手拖动排序：`Icons` 加 `.handle`，`.remove` 改成 ×；`PlayerStore.moveInQueue(from:to:)`；`QueuePanelView` 里手写拖动（见下）。同时修了两处：快速按住把手下滑时面板先被下拉再弹回（列表下拉不再接管从把手起手的触摸）；拖动被打断时状态卡住（`@GestureState` 复位时收尾）。
- `05397ec` 文档同步（README、本文 §3.5 / §6、PRD）。
- 拖到列表上下边缘自动滚动（`QueuePanelView.swift`）：上边缘视口顶下 44pt，下边缘距屏底 64～20pt（同样 44pt 加速带，避开 34pt Home 条），80→520 pt/s；起拖点就在边缘带内时先不武装，往该方向拉超 8pt 或先离开感应区才武装；到顶/底后直接停循环、零空转。
- 行尾图标经用户真机多轮调整后定稿：18pt、`Palette.label3`，× 和把手同高；点击区各 36 宽、以图标为中心，把手的点击区延伸到屏幕右缘；图标的右缘对齐行的 20 留白。

### 实现要点（`moff/Views/QueuePanelView.swift`）

- 状态：`reorder: Reorder?`（被拖行 id、起始下标 `from`、当前落点 `slot`、起拖偏移 `startOffset`、上下边缘武装标志 `canScrollUp` / `canScrollDown`）、`lift`（被拖行相对自然位置的位移）、`layout`（引用类 `QueueLayout`，存 `frames`、`content`、`viewport`、`scroll`、`targetOffset`、`fingerY`、`translation`）、`autoScroll: Task<Void, Never>?`、`@GestureState touching`（手势还在进行）、`settle`（让位和落位共用的 0.2s 曲线）。
- 行的修饰符顺序：`.offset(y:)` → `.onGeometryChange`（量的是自然位置，必须放在 `.offset` 外面）→ `.animation(settle, value: shift(at:))` → `.zIndex` → `.shadow`。
- `handleDrag(id:)`：`DragGesture(minimumDistance: 0, coordinateSpace: .global)` 加 `.updating($touching)`；`lift = translation + (offsetY - startOffset)` 与列表滚动抵消，被拖行只跟手指净位移；`slot` = 其他行里中点在被拖行中点之上的数量。把手上用的是 `.highPriorityGesture`。
- 自动滚动：`.onScrollGeometryChange(for: ScrollGeometry.self)` 持续同步 `layout.scroll` 并保留 `scrolled` 判断；`scrollBounds` 算合法范围，`edgeSpeed` 按边缘带位置算 80→520 pt/s（含顶/底 0.5pt 容差，避免到达或已在极限时反复启停/空转）；`updateAutoScroll` 启约 60Hz `Task` 按 `ContinuousClock` 真实 `dt`（上限 0.05s）推进，禁动画事务内同步 `scroll.scrollTo(y: next)` 与 `lift`，事务外调 `updateSlot` 保留其余行 0.2s 让位动画；松手、手势打断（`touching`）、`.onDisappear`、离开边缘与到达极限退出循环，末尾 `!Task.isCancelled` 防止旧任务误清掉新任务。
- 面板下拉 `listDrag` 的接管条件里有 `reorder == nil` 和 `!onHandle(startLocation)`；`onHandle` 只看还在队列里的行。
- 手势被打断时 `onEnded` 不回调，靠 `.onChange(of: touching)` 在复位时停掉自动滚动并把 `reorder` / `lift` 清掉，不改队列。
- `moveInQueue`：先取 `current?.id`，再对 `queue` 删和插；非随机时 `playOrder = queue`，并按当前曲 id 重定位 `currentIndex`。

### 已验证 / 未验证

- 模拟器（iOS 27.2，`moff-probe`）合成触摸验证过：
  - 基础拖动：快拖、慢拖落点正确；拖动中面板位移为 0；从行正文下拉正常；移除行后的空白区右缘能下拉；拖动中把被拖行移除会触发打断复位；混合行高的让位正确。曲库行与改动前逐像素一致。
  - 边缘自动滚动：向下滚动并落位、向上滚动到顶、起拖点在边缘带悬停不抢跑、边缘起拖上拉 25pt 武装滚动、短列表（3 首）拖到底不触发、滚到最底后立即退出循环不空转、列表已在顶部时把中间行拖到第 0 行零启动不空转；`scroll.scrollTo(y:)` 与 `contentOffset.y` 误差 ≤ 0.33pt（1 物理像素）。
- 真机（iOS 27.0）：用户验收过基础拖动、行尾图标样式，以及边缘自动滚动手感（最后一步补的「顶/底 0.5pt 容差防极限空转」与 `scrollBounds` 抽取经双构建与模拟器验证，未再单独跑真机）。
- 没验证：iOS 26（本机没有运行时）；系统手势、多指打断（模拟器造不出来，只有「代码移除被拖行」这一种取消路径跑过）；大队列拖动时的帧率（每帧重绘整个面板）。
- 已知限制：VoiceOver 下不能排序。
- 遗留：`33530b1` 的提交说明写了「iOS 26 / 27 行为一致」，说过头了，实际是同一套代码、未实测；`demo/prd.html` 队列一行还留着原型的「三段：正在播放 / 接下来 / 已播放」「随机开启时按随机顺序显示」，与实现不符，没动。

### 测试设施（未入库，放在系统临时目录，重启会丢）

- 仓库副本加一个探针入口：环境变量 `MOFF_PROBE` 指定模式，直接显示队列面板并灌入 30 首假数据；装在专用模拟器 `moff-probe`（iPhone 17e，iOS 27.2）上，不碰日常用的两台模拟器。目录名 `moff-probe`、`moff-probe-tools`（同步、构建、截图、加日志、合成拖动的脚本）、`moff-shots`（截图）。
- 一个手写的 XCUITest 工程（目录 `moff-uitest`）：单条测试，按住把手拖动，起点、速度、距离、按住时长由参数文件给，用来合成拖动并截图、取日志。本机没有不抢鼠标的合成触摸工具，XCUITest 是可行的一条路。
- 坑：显示该面板的测试壳必须同时注入 `LibraryStore` 和 `PlayerStore`，否则启动即崩；同步副本时别用 `rsync --delete`，也别覆盖探针入口文件。
- 临时目录清空后按以上要点重建。
