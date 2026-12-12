# Moff

iOS 离线音乐播放器。没有账号、没有服务端、没有第三方依赖：把本地音乐文件导进来，它能认、能放、能在锁屏上控制。

仅支持 iPhone，iOS 26.0 及以上。开发中，准备上架 App Store；上架前的决定与待办见 [`doc/roadmap.md`](doc/roadmap.md)。

## 功能

**导入**
- 从「文件」App 导入单个文件或整个文件夹，保留文件夹层级
- 支持 MP3 / M4A / WAV / FLAC，其他格式会列在失败清单里
- 用 SHA-256 识别重复文件：同一首歌导两次只保留一份
- 导入过程显示「正在导入 n / m」，结束后有汇总：已添加 / 跳过（重复）/ 失败（附原因）

**曲库**
- 自动读取曲名、歌手、专辑、序号、封面；没有标签的回退到文件名、未知歌手、未知专辑
- 按歌曲、专辑、歌手、收藏浏览；最近播放按 今天 / 昨天 / 本周 / 更早 分组
- 搜索覆盖曲名、歌手、专辑
- 编辑模式多选删除歌曲或专辑（删除会移走 `Documents/Music` 里的文件）

**播放**
- 点哪首，所在列表就是播放队列
- 播放模式一个按钮循环切换：列表循环 / 随机循环 / 单曲循环，切换时有文案提示
- 随机不重排队列（面板顺序不受随机影响），只随机决定「接下来」播什么：播完一遍重新洗牌，切走后恢复原顺序；单曲循环重播当前曲，手动切歌照常
- 队列面板按顺序列出整个队列、当前曲高亮，打开时滚到当前曲，可点歌、行尾图标移除、按住行尾把手拖动排序；点遮罩或下拉关闭
- 列表行左滑收藏；正在播放的曲名标主题色
- 迷你播放器常驻底部，顶边一条进度线
- 后台播放、锁屏与控制中心的信息和控制（播放 / 暂停 / 上下首 / 进度），来电或拔出耳机时自动暂停

**外观**
- 深浅色跟随系统，主色绿色
- 标题用系统衬线字体 New York，正文 SF Pro，中文回退苹方
- 界面基线是 [`demo/prd.html`](demo/prd.html) 里的可交互原型（v1 设计稿），设计决策与实施记录见 [`HANDOFF.md`](HANDOFF.md)

## 截图

<!-- 截图待补 -->

## 技术栈

Swift（语言模式 5，Xcode 27 自带编译器）+ SwiftUI，仅用系统框架：AVFoundation（播放、元数据）、CryptoKit（哈希）、ImageIO（封面降采样）、MediaPlayer（锁屏信息与远程控制）、UniformTypeIdentifiers。

- 单个 `AVQueuePlayer` 配自管队列：稳定态只留「当前 + 下一首」实现无缝衔接，开启 `AVURLAssetPreferPreciseDurationAndTimingKey` 裁掉 FLAC 尾块静音与 MP3（Xing/LAME）编码填充
- 曲库是一个 Codable 的 JSON 文件，原子写入；音频在 `Documents/Music`，曲库与封面在 `Application Support`，都不备份到 iCloud
- 曲目的 ID 是文件内容的 SHA-256，改名、移动都不变
- 哈希、拷贝、元数据读取、图片解码都在后台线程，主线程只做界面

## 构建与运行

需要 Xcode 27 或更新版本。

1. 打开 `moff.xcodeproj`
2. 在 Signing & Capabilities 里选自己的 Team（跑模拟器不需要；用免费 Apple ID 签的真机包 7 天过期，到期重新运行一次即可）
3. 选设备运行。首次真机安装需在 设置 → 通用 → VPN 与设备管理 里信任开发者
4. 先把音乐文件放进手机「文件」App（AirDrop 即可），再在 Moff 里导入：曲库为空时点中央的「从「文件」导入」，否则走 齿轮 → 设置 → 导入音乐

用模拟器的话，把音乐文件放进模拟器的「文件」App 即可，流程相同。

## 目录结构

```
moff/
  Moff.swift                 入口，创建 store 并接线
  Models/                    Track、排序与分组
  Stores/                    LibraryStore（曲库 / 导入 / 收藏 / 播放记录）
                             PlayerStore（播放器、队列、播放模式）
  Services/                  FileHasher、MusicImporter、MetadataReader、NowPlayingCoordinator
  Views/                     曲库页、各列表 / 详情页、播放页、迷你播放器、队列面板、导入胶囊、图标、主题
demo/                        设计原型（冻结的 v1 设计稿）
design/                      图标源稿
doc/roadmap.md               上架前的决定与待办
HANDOFF.md                   设计决策、实施记录、已知问题
```

## 已知问题

- Cmd+R 无线调试时首次点歌有明显停顿：LLDB 日志抓到首次音频库加载期间的内部暂停与连续单线程步进。有线调试后长停顿明显减轻，仍有轻微卡顿；关闭 Debug executable 或从手机桌面启动时正常。详见 HANDOFF §13
- 设置页目前只有「导入音乐」，其余项见 roadmap
- 曲库根页面没有右滑返回（隐藏了系统导航栏）
- 只有中文界面，英文本地化排在 roadmap 里

## 协议

源码以 [Moff Source-Available License](LICENSE) 公开：可以查看、修改、自用、fork；**未经许可不得商用，也不得在任何应用商店发布基于本代码的 app**；「Moff」名称与图标不在授权范围内。它不是 OSI 认证的开源协议。
