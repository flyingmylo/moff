import AVFoundation
import Observation

/// 播放模式：列表循环 / 随机循环 / 单曲循环。
enum PlayMode {
    case repeatAll, shuffle, repeatOne
}

/// 封装单个 AVPlayer 与自管队列（HANDOFF §3.3）。
@MainActor
@Observable
final class PlayerStore {
    private(set) var queue: [Track] = []        // 队列，保持来源列表的顺序（面板按它显示），不随随机重排
    /// 实际播放顺序。非随机时与 queue 相同；随机只打乱「接下来」，切出随机恢复原顺序。
    private var playOrder: [Track] = []
    private var currentIndex = 0                // 当前曲在 playOrder 里的位置
    private(set) var isPlaying = false
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0   // 当前 AVPlayerItem 的时长
    private(set) var context = "歌曲"           // 队列来源（所在列表的标题）
    /// 播放模式，默认列表循环。进随机只打乱「接下来」，切出随机恢复原顺序。
    var mode: PlayMode = .repeatAll { didSet { if (mode == .shuffle) != (oldValue == .shuffle) { applyShuffle() } } }

    /// 一首开始播放时回调（曲库记 playCount / lastPlayedAt）。
    var onTrackStarted: (@MainActor (Track) -> Void)?

    private let player = AVQueuePlayer()   // 【临时验证】无缝播放：原来是 AVPlayer
    private let nowPlaying = NowPlayingCoordinator()
    // 【临时验证】无缝播放探针：系统队列里稳定态只留「当前 + 下一首」，播完由系统自然衔接。
    private var currentItemObservation: NSKeyValueObservation?
    private var entryIndex: [ObjectIdentifier: Int] = [:]   // 队列里的 item → 在 playOrder 里的位置
    private var loadingItem: AVPlayerItem?                   // load 自己接上的当前项（KVO 要忽略）
    private var followedItem: AVPlayerItem?                  // 已跟随过的系统当前项
    /// 上次把已播时间同步到锁屏的时刻（播放中每 5 秒一次）。
    private var lastPublished: Double = 0
    /// 每次 load 递增；item 在后台创建，回来时若已经换歌就丢弃。
    private var loadToken = 0
    /// 当前曲的 AVPlayerItem 是否已接到播放器上（没接上之前 play() 只记意图，不碰旧 item）。
    private var itemReady = false
    /// 进行中的 seek 编号，0 表示没有。完成前周期回调报的还是旧进度，要丢掉，否则界面会闪一下旧时间。
    private var seekID = 0

    var current: Track? { playOrder.indices.contains(currentIndex) ? playOrder[currentIndex] : nil }

    init() {
        player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            MainActor.assumeIsolated {
                // 新 item 还没接上时，回调报的是旧曲进度，不能算到新曲头上。
                guard time.isNumeric, let self, self.itemReady, self.seekID == 0 else { return }
                self.currentTime = time.seconds
                if self.currentTime - self.lastPublished >= 5 { self.publishNowPlaying() }
            }
        }
        player.actionAtItemEnd = .advance   // 播完由系统自动切到队列里的下一项
        currentItemObservation = player.observe(\.currentItem, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.currentItemDidChange() }   // KVO 回调不保证在主线程
        }
        nowPlaying.onPlay = { [weak self] in self?.play() }
        nowPlaying.onPause = { [weak self] in self?.pause() }
        nowPlaying.onToggle = { [weak self] in self?.toggle() }
        nowPlaying.onNext = { [weak self] in self?.next() }
        nowPlaying.onPrevious = { [weak self] in self?.previous() }
        nowPlaying.onSeek = { [weak self] in self?.seek(to: $0) }
        nowPlaying.onArtworkReady = { [weak self] in self?.publishNowPlaying() }
    }

    func toggle() { isPlaying ? pause() : play() }

    func play() {
        isPlaying = true
        if itemReady { player.play() }
        publishNowPlaying()
    }

    func pause() {
        player.pause()
        isPlaying = false
        publishNowPlaying()
    }

    /// 以所在列表为队列，从 index 开始播放（列表点即播）。
    func setQueue(_ tracks: [Track], startAt index: Int, context title: String = "歌曲") {
        guard tracks.indices.contains(index) else { return }
        queue = tracks
        playOrder = tracks
        currentIndex = index   // 先定位再洗：随机只打乱「接下来」，点的那首不会被换掉
        context = title
        if mode == .shuffle { shuffleUpcoming() }
        load(index, autoplay: true)
    }

    /// 手动下一首：到队尾回第一首（随机下重新洗牌），并开始播放。
    func next() {
        guard !playOrder.isEmpty else { return }
        if currentIndex + 1 < playOrder.count {
            load(currentIndex + 1, autoplay: true)
        } else {
            if mode == .shuffle { reshuffle() }
            load(0, autoplay: true)
        }
    }

    /// 进度超过 3 秒回到开头，否则上一首（队首回队尾）。
    func previous() {
        guard !playOrder.isEmpty else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        load((currentIndex - 1 + playOrder.count) % playOrder.count, autoplay: true)
    }

    /// 队列面板点行：切到 queue 里第 index 首并开始播放。随机下把它提到当前位置之后，已播 / 未播的划分不变。
    func jumpTo(_ index: Int) {
        guard queue.indices.contains(index) else { return }
        let id = queue[index].id
        guard let i = playOrder.firstIndex(where: { $0.id == id }) else { return }
        if mode == .shuffle {
            let track = playOrder.remove(at: i)
            if i <= currentIndex { currentIndex -= 1 }
            playOrder.insert(track, at: currentIndex + 1)
            load(currentIndex + 1, autoplay: true)
        } else {
            load(i, autoplay: true)
        }
    }

    func seek(to seconds: Double) {
        guard itemReady else { return }
        currentTime = seconds
        seekID += 1
        let id = seekID
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600)) { [weak self] _ in
            // 被后来的 seek 打断时这里也会回调，所以只认最新那次
            MainActor.assumeIsolated { if self?.seekID == id { self?.seekID = 0 } }
        }
        publishNowPlaying()
    }

    /// 从队列移除（原型 removeFromQueue）：移到当前曲前面则位置前移；移除当前曲则同位置接着播；删空则停止。
    func removeFromQueue(at index: Int) {
        guard queue.indices.contains(index) else { return }
        let track = queue.remove(at: index)
        guard let i = playOrder.firstIndex(where: { $0.id == track.id }) else { return }
        playOrder.remove(at: i)
        if playOrder.isEmpty {
            stop()
        } else if i < currentIndex {
            currentIndex -= 1
        } else if i == currentIndex {
            load(min(currentIndex, playOrder.count - 1), autoplay: true)
        }
    }

    /// 拖动排序：只改面板顺序。非随机时播放顺序跟着变、当前曲不中断；随机时实际播放顺序不动。
    func moveInQueue(from source: Int, to destination: Int) {
        guard queue.indices.contains(source), queue.indices.contains(destination), source != destination else { return }
        let currentID = current?.id
        let track = queue.remove(at: source)
        queue.insert(track, at: destination)
        if mode != .shuffle {
            playOrder = queue
            currentIndex = queue.firstIndex { $0.id == currentID } ?? currentIndex
        }
    }

    /// 曲库删歌时同步清队列：当前曲被删则同下标接着播（原来暂停就保持暂停），删空则停止。
    func removeTracks(with ids: Set<String>) {
        let currentID = current?.id
        queue.removeAll { ids.contains($0.id) }
        playOrder.removeAll { ids.contains($0.id) }
        if queue.isEmpty {
            stop()
        } else if let currentID, !ids.contains(currentID), let i = playOrder.firstIndex(where: { $0.id == currentID }) {
            currentIndex = i
        } else {
            load(min(currentIndex, playOrder.count - 1), autoplay: isPlaying)
        }
    }

    private func stop() {
        loadToken += 1
        itemReady = false
        player.removeAllItems()
        entryIndex = [:]
        currentIndex = 0
        currentTime = 0
        duration = 0
        isPlaying = false
        publishNowPlaying()
    }

    /// 随机只打乱「接下来」的部分，「已播放」保持真实。
    private func shuffleUpcoming() {
        guard currentIndex + 1 < playOrder.count else { return }
        playOrder = Array(playOrder[...currentIndex]) + playOrder[(currentIndex + 1)...].shuffled()
    }

    private func applyShuffle() {
        guard !playOrder.isEmpty else { return }
        if mode == .shuffle {
            shuffleUpcoming()
        } else {
            // 切出随机：播放顺序回到 queue 原顺序，上一首 / 下一首 / 到队尾回第一首都和面板显示一致
            let id = current?.id
            playOrder = queue
            currentIndex = queue.firstIndex { $0.id == id } ?? 0
        }
    }

    /// 一遍播完重洗整队，别让新一遍以刚播完的那首开头。
    private func reshuffle() {
        var next = playOrder.shuffled()
        if next.count > 1, let last = current?.id, next[0].id == last,
           let i = next.firstIndex(where: { $0.id != last }) {
            next.swapAt(0, i)
        }
        playOrder = next
    }

    /// AVPlayerItem(url:) 会同步 XPC 到媒体服务（沙盒注册等），主线程上要 10 ms 左右，放到后台创建。
    private nonisolated static func makeItem(at url: URL) -> AVPlayerItem { AVPlayerItem(url: url) }

    private func load(_ index: Int, autoplay: Bool) {
        currentIndex = index
        currentTime = 0
        duration = 0
        loadToken += 1
        let token = loadToken
        itemReady = false
        seekID = 0   // 换了 item，旧的 seek 回调晚到也清不到新状态
        if autoplay {
            isPlaying = true
            onTrackStarted?(playOrder[index])
        }
        publishNowPlaying()
        let url = playOrder[index].url
        Task {
            let item = await Task.detached(priority: .userInitiated) { Self.makeItem(at: url) }.value
            guard token == loadToken else { return }
            itemReady = true
            entryIndex = [ObjectIdentifier(item): index]
            loadingItem = item
            followedItem = item
            player.removeAllItems()
            player.insert(item, after: nil)
            if isPlaying { player.play() }
            enqueueSuccessor()
            let seconds = (try? await item.asset.load(.duration))?.seconds ?? 0
            if token == loadToken {
                duration = seconds.isFinite ? seconds : 0
                publishNowPlaying()
            }
        }
    }

    // MARK: - 【临时验证】无缝播放探针（doc/gapless-playback-plan.md 第一步）

    /// 系统当前项变了：load 自己接上的项不算；其余就是系统自然切到了预排的下一首。
    private func currentItemDidChange() {
        guard let item = player.currentItem else { return }   // load / stop 清队列时的 nil
        if loadingItem === item { loadingItem = nil; return }
        guard followedItem !== item else { return }
        followAdvance(to: item)
    }

    /// 系统已切到 item：业务状态跟上去（原 advance() 的活），再排入新的下一首。
    private func followAdvance(to item: AVPlayerItem) {
        guard let index = entryIndex[ObjectIdentifier(item)] else { return }
        followedItem = item
        // 预排后队列被改过、item 已对不上曲目：按当前位置重建
        let url = (item.asset as? AVURLAsset)?.url
        guard playOrder.indices.contains(index), playOrder[index].url == url else {
            if playOrder.isEmpty { stop() } else { load(min(index, playOrder.count - 1), autoplay: isPlaying) }
            return
        }
        currentIndex = index
        currentTime = 0
        duration = 0
        seekID = 0
        onTrackStarted?(playOrder[index])
        publishNowPlaying()
        enqueueSuccessor()
        Task {
            let seconds = (try? await item.asset.load(.duration))?.seconds ?? 0
            guard player.currentItem === item else { return }
            duration = seconds.isFinite ? seconds : 0
            publishNowPlaying()
        }
    }

    /// 自然结束后的下一首在 playOrder 里的位置：单曲循环 = 同一首的新实例；其余下一个位置，队尾回第一首（随机下暂不重洗）。
    private func successorIndex(after index: Int) -> Int? {
        guard playOrder.indices.contains(index) else { return nil }
        return mode == .repeatOne ? index : (index + 1) % playOrder.count
    }

    /// 把下一首的 item 排到当前项之后，让系统提前准备，播完无缝衔接。
    private func enqueueSuccessor() {
        guard let current = player.currentItem, let index = entryIndex[ObjectIdentifier(current)],
              player.items().count < 2, let next = successorIndex(after: index) else { return }
        let token = loadToken
        let url = playOrder[next].url
        Task {
            let item = await Task.detached(priority: .userInitiated) { Self.makeItem(at: url) }.value
            guard token == loadToken else { return }
            if player.currentItem === current, player.canInsert(item, after: current) {
                entryIndex[ObjectIdentifier(item)] = next
                player.insert(item, after: current)
            } else if player.currentItem == nil {   // 极短曲：当前项已播完、队列空了，直接接上
                entryIndex[ObjectIdentifier(item)] = next
                player.insert(item, after: nil)
                if isPlaying { player.play() }
            }
        }
    }

    private func publishNowPlaying() {
        lastPublished = currentTime
        nowPlaying.publish(track: current, isPlaying: isPlaying, elapsed: currentTime, duration: duration)
    }
}
