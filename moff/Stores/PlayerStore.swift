import AVFoundation
import Observation
import os

/// 播放模式：列表循环 / 随机循环 / 单曲循环。
enum PlayMode {
    case repeatAll, shuffle, repeatOne
}

/// 封装 AVQueuePlayer 与自管队列：系统队列稳定态只留「当前 + 下一首」，播完由系统衔接（doc/gapless-playback-plan.md）。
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
    var mode: PlayMode = .repeatAll {
        didSet {
            syncCurrentItemIfNeeded()
            if (mode == .shuffle) != (oldValue == .shuffle) { applyShuffle() }
            refreshSuccessor()   // 单曲循环 ↔ 其余模式：预排的下一首也变了
        }
    }

    /// 一首开始播放时回调（曲库记 playCount / lastPlayedAt）。
    var onTrackStarted: (@MainActor (Track) -> Void)?

    private let player = AVQueuePlayer()
    private let nowPlaying = NowPlayingCoordinator()
    // 无缝播放（doc/gapless-playback-plan.md）：系统队列里稳定态只留「当前 + 下一首」，播完由系统衔接。
    private var playerItemObservation: NSKeyValueObservation?
    private var currentStatusObservation: NSKeyValueObservation?
    private var successorStatusObservation: NSKeyValueObservation?
    /// 业务认定的系统当前项（load 接上的，或系统自然切过来的）。nil = 新 item 还没接上，或已停止 / 失败已清理。
    private var currentItem: AVPlayerItem?
    /// 预排的下一首，nil = 没有可排的。
    private var successor: Successor?
    /// 每次换预排计划递增；后台创建回来时计划已经换了就丢弃。
    private var planToken = 0
    /// 已经明确失败的下一首：同一首不重复预排，换歌后清除。
    private var failedSuccessorURL: URL?

    private nonisolated static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Moff", category: "Playback")

    /// 预排到系统队列里的下一首。
    private struct Successor {
        var index: Int               // 切入后在 playOrder 里的位置（随机跨轮时为 0）
        let url: URL
        var nextRound: [Track]?      // 随机到达本轮最后一首时预定的下一轮顺序；真正切入后才提交到 playOrder
        var item: AVPlayerItem?      // nil = 还在后台创建
    }
    /// 上次把已播时间同步到锁屏的时刻（播放中每 5 秒一次）。
    private var lastPublished: Double = 0
    /// 每次 load 递增；item 在后台创建，回来时若已经换歌就丢弃。
    private var loadToken = 0
    /// 当前曲的 AVPlayerItem 是否已接到播放器上（没接上之前 play() 只记意图，不碰旧 item）。
    private var itemReady = false
    /// 单调递增的 seek 编号，永不归零；换歌时递增，避免旧回调晚到撞上新 seek。
    private var seekToken = 0
    /// 是否有未完成的 seek。完成前周期回调报的还是旧进度，要丢掉，否则界面会闪一下旧时间。
    private var seeking = false

    var current: Track? { playOrder.indices.contains(currentIndex) ? playOrder[currentIndex] : nil }

    init() {
        player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            MainActor.assumeIsolated {
                // 新 item 还没接上或已清理时，回调报的不是当前曲进度，不能算到当前曲头上。
                guard time.isNumeric, let self, self.itemReady, self.currentItem != nil, !self.seeking else { return }
                self.currentTime = time.seconds
                if self.currentTime - self.lastPublished >= 5 { self.publishNowPlaying() }
            }
        }
        player.actionAtItemEnd = .advance   // 播完由系统自动切到队列里的下一项
        playerItemObservation = player.observe(\.currentItem, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in self?.currentItemDidChange() }   // KVO 回调不保证在主线程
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
        guard !playOrder.isEmpty else { return }
        // 当前曲之前失败被清理，或播完后因预排失败队列已空：重新加载当前曲
        if itemReady, currentItem == nil || (player.currentItem == nil && successor == nil) {
            load(currentIndex, autoplay: true)
            return
        }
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

    /// 手动下一首：非单曲循环且预排目标一致时直接推进，否则重新加载；暂停时也会开始播放。
    func next() {
        syncCurrentItemIfNeeded()
        guard !playOrder.isEmpty else { return }
        if canAdvanceToSuccessor() {
            isPlaying = true
            player.advanceToNextItem()
            syncCurrentItemIfNeeded()
            if isPlaying, currentItem != nil { player.play() }
            return
        }
        if currentIndex + 1 < playOrder.count {
            load(currentIndex + 1, autoplay: true)
        } else {
            if mode == .shuffle {
                playOrder = successor?.nextRound.flatMap { isValidNextRound($0) ? $0 : nil } ?? shuffledNextRound()
            }
            load(0, autoplay: true)
        }
    }

    /// 进度超过 3 秒回到开头，否则上一首（队首回队尾）。
    func previous() {
        syncCurrentItemIfNeeded()
        guard !playOrder.isEmpty else { return }
        if currentTime > 3 {
            if currentItem != nil, player.currentItem != nil {
                seek(to: 0)
            } else {
                load(currentIndex, autoplay: isPlaying)
            }
            return
        }
        load((currentIndex - 1 + playOrder.count) % playOrder.count, autoplay: true)
    }

    /// 队列面板点行：切到 queue 里第 index 首并开始播放。随机下把它提到当前位置之后，已播 / 未播的划分不变。
    func jumpTo(_ index: Int) {
        syncCurrentItemIfNeeded()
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
        guard itemReady, currentItem != nil else { return }
        currentTime = seconds
        seekToken += 1
        let token = seekToken
        seeking = true
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600)) { [weak self] _ in
            // 被后来的 seek 或换歌打断时这里也会回调，所以只认最新那次
            MainActor.assumeIsolated { if self?.seekToken == token { self?.seeking = false } }
        }
        publishNowPlaying()
    }

    /// 从队列移除（原型 removeFromQueue）：移到当前曲前面则位置前移；移除当前曲则同位置接着播；删空则停止。
    func removeFromQueue(at index: Int) {
        syncCurrentItemIfNeeded()
        guard queue.indices.contains(index) else { return }
        let track = queue.remove(at: index)
        guard let i = playOrder.firstIndex(where: { $0.id == track.id }) else { return }
        playOrder.remove(at: i)
        if playOrder.isEmpty {
            stop()
        } else if i < currentIndex {
            currentIndex -= 1
            refreshSuccessor()   // 位置都前移了一位，预排项记的位置要跟着改
        } else if i == currentIndex {
            load(min(currentIndex, playOrder.count - 1), autoplay: true)
        } else {
            refreshSuccessor()   // 移除的可能正是预排的那首
        }
    }

    /// 拖动排序：只改面板顺序。非随机时播放顺序跟着变、当前曲不中断；随机时实际播放顺序不动。
    func moveInQueue(from source: Int, to destination: Int) {
        syncCurrentItemIfNeeded()
        guard queue.indices.contains(source), queue.indices.contains(destination), source != destination else { return }
        let currentID = current?.id
        let track = queue.remove(at: source)
        queue.insert(track, at: destination)
        if mode != .shuffle {
            playOrder = queue
            currentIndex = queue.firstIndex { $0.id == currentID } ?? currentIndex
            refreshSuccessor()   // 非随机时播放顺序跟着面板变
        }
    }

    /// 曲库删歌时同步清队列：当前曲被删则同下标接着播（原来暂停就保持暂停），删空则停止。
    func removeTracks(with ids: Set<String>) {
        syncCurrentItemIfNeeded()
        let currentID = current?.id
        queue.removeAll { ids.contains($0.id) }
        playOrder.removeAll { ids.contains($0.id) }
        if queue.isEmpty {
            stop()
        } else if let currentID, !ids.contains(currentID), let i = playOrder.firstIndex(where: { $0.id == currentID }) {
            currentIndex = i
            refreshSuccessor()   // 被删的可能正是预排的那首
        } else {
            load(min(currentIndex, playOrder.count - 1), autoplay: isPlaying)
        }
    }

    private func stop() {
        loadToken += 1
        itemReady = false
        clearPlayerQueue()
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

    /// 生成下一轮随机顺序：多于一首时，别让新一轮以当前曲开头。
    private func shuffledNextRound() -> [Track] {
        var next = playOrder.shuffled()
        if next.count > 1, let last = current?.id, next[0].id == last,
           let i = next.firstIndex(where: { $0.id != last }) {
            next.swapAt(0, i)
        }
        return next
    }

    /// 预定的下一轮随机顺序是否仍然有效（曲目集合未变，且首曲不是当前曲）。
    private func isValidNextRound(_ round: [Track]) -> Bool {
        guard round.count == playOrder.count,
              let first = round.first, first.id != current?.id else { return false }
        return Set(round.map(\.id)) == Set(playOrder.map(\.id))
    }

    /// 创建 AVPlayerItem（放到后台，避开主线程同步 XPC）。
    /// 开启精确时长与时间线，让系统按文件头裁掉 FLAC 尾块静音与 MP3（Xing/LAME）编码填充。
    private nonisolated static func makeItem(at url: URL) -> AVPlayerItem {
        AVPlayerItem(asset: AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true]))
    }

    private func load(_ index: Int, autoplay: Bool) {
        currentIndex = index
        currentTime = 0
        duration = 0
        loadToken += 1
        let token = loadToken
        itemReady = false
        // 手动切歌先停旧音频、作废预排：不再可能在新 item 创建期间自然切到旧预排项（方案 §3.1）
        clearPlayerQueue()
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
            currentItem = item
            player.insert(item, after: nil)
            observeStatus(of: item, asCurrent: true)
            guard currentItem === item else { return }   // 若一接入即失败，不再启动或预排
            if isPlaying { player.play() }
            refreshSuccessor()
            let seconds = (try? await item.asset.load(.duration))?.seconds ?? 0
            if token == loadToken, currentItem === item {
                duration = seconds.isFinite ? seconds : 0
                publishNowPlaying()
            }
        }
    }

    // MARK: - 无缝播放（doc/gapless-playback-plan.md）

    /// 核对系统真实当前项：系统可能刚自然切到下一首，但 KVO 派发到主线程的 Task 还没执行。
    private func syncCurrentItemIfNeeded() {
        guard let item = player.currentItem, currentItem !== item else { return }
        followAdvance(to: item)
    }

    /// 系统当前项变了：自己接上的、跟随过的都不算，其余就是系统自然切到了预排的下一首，或队列播空。
    private func currentItemDidChange() {
        guard let item = player.currentItem else {
            handleQueueEmptied()
            return
        }
        guard currentItem !== item else { return }
        followAdvance(to: item)
    }

    /// 系统队列播空了（当前曲已结束，且没有预排项接上）：停在曲尾等用户操作。
    private func handleQueueEmptied() {
        // load / stop / 失败清理主动清空时 currentItem 已置 nil；预排项还在创建时 successor 非 nil，等它回来接上。
        guard player.currentItem == nil, currentItem != nil, successor == nil else { return }
        currentItem = nil
        currentStatusObservation = nil
        player.pause()
        if duration > 0 { currentTime = duration }
        if isPlaying {
            isPlaying = false
            publishNowPlaying()
        }
    }

    /// 系统已切到 item（预排的下一首接上了）：业务状态跟过去，再准备新的下一首。
    private func followAdvance(to item: AVPlayerItem) {
        let url = (item.asset as? AVURLAsset)?.url
        let index: Int
        let nextRound: [Track]?
        if let s = successor, s.item === item {
            index = s.index
            nextRound = s.nextRound
        } else if let url, let i = playOrder.firstIndex(where: { $0.url == url }) {
            index = i   // 不是当前计划排的：按文件位置兜底
            nextRound = nil
        } else {
            // 系统切到了已不在业务队列里的旧 item：纠回业务队列
            successor = nil
            successorStatusObservation = nil
            currentItem = item
            if playOrder.isEmpty { stop() } else { load(min(currentIndex, playOrder.count - 1), autoplay: isPlaying) }
            return
        }
        successor = nil
        successorStatusObservation = nil
        currentItem = item
        failedSuccessorURL = nil
        if let nextRound, isValidNextRound(nextRound) {
            playOrder = nextRound
        }
        // 预排后队列被改过、item 已对不上位置：按当前位置重建
        guard playOrder.indices.contains(index), playOrder[index].url == url else {
            if playOrder.isEmpty { stop() } else { load(min(index, playOrder.count - 1), autoplay: isPlaying) }
            return
        }
        currentIndex = index
        let t = item.currentTime().seconds
        currentTime = t.isFinite ? max(0, t) : 0
        duration = playOrder[index].duration   // 先用曲库里的时长兜底，再按 item 精确值补正（方案 §3.1）
        seekToken += 1
        seeking = false
        observeStatus(of: item, asCurrent: true)
        guard currentItem === item else { return }   // 若切过来时已失败，不记播放也不继续预排
        if isPlaying { onTrackStarted?(playOrder[index]) }
        publishNowPlaying()
        refreshSuccessor()
        Task {
            let seconds = (try? await item.asset.load(.duration))?.seconds ?? 0
            guard currentItem === item else { return }
            duration = seconds.isFinite ? seconds : 0
            publishNowPlaying()
        }
    }

    /// 已预排的下一首是否可直接作为手动「下一首」推进（方案 §4 / §5）。
    private func canAdvanceToSuccessor() -> Bool {
        // 单曲循环预排的是当前曲重复项，手动下一首要按列表顺序切，不复用。
        guard mode != .repeatOne,
              itemReady,
              let current = currentItem, player.currentItem === current,
              let s = successor, let nextItem = s.item, nextItem.status != .failed else { return false }
        let items = player.items()
        guard items.count >= 2, items[0] === current, items[1] === nextItem else { return false }
        if currentIndex + 1 < playOrder.count {
            return s.index == currentIndex + 1
                && s.url == playOrder[currentIndex + 1].url
                && s.nextRound == nil
        }
        if mode == .shuffle, playOrder.count > 1 {
            guard let round = s.nextRound, isValidNextRound(round) else { return false }
            return s.index == 0 && s.url == round[0].url
        }
        return s.index == 0 && s.url == playOrder[0].url && s.nextRound == nil
    }

    /// 非随机跨轮场景下，自然结束后的下一首位置：单曲循环 = 当前位置，其余下一位、队尾回首。
    private func successorIndex(after index: Int) -> Int? {
        guard playOrder.indices.contains(index) else { return nil }
        return mode == .repeatOne ? index : (index + 1) % playOrder.count
    }

    /// 让系统队列里的预排项等于「按当前模式算出的下一首」。当前曲换了、模式 / 队列变了之后调用。
    private func refreshSuccessor() {
        syncCurrentItemIfNeeded()
        // 允许两种状态：当前曲正在队列里，或极短曲已播完正在等预排项接上
        guard let current = currentItem,
              player.currentItem === current || (player.currentItem == nil && successor != nil) else { return }

        let nextIndex: Int
        let url: URL
        let nextRound: [Track]?
        if mode == .shuffle, currentIndex == playOrder.count - 1, playOrder.count > 1 {
            // 随机到本轮最后一首：保留仍有效的预定下一轮（重复刷新不重洗），队列变了再重洗。
            let round = successor?.nextRound.flatMap { isValidNextRound($0) ? $0 : nil } ?? shuffledNextRound()
            nextIndex = 0
            url = round[0].url
            nextRound = round
        } else {
            guard let next = successorIndex(after: currentIndex) else {
                dropSuccessor()
                handleQueueEmptied()
                return
            }
            nextIndex = next
            url = playOrder[next].url
            nextRound = nil
        }

        guard url != failedSuccessorURL else {
            dropSuccessor()
            handleQueueEmptied()
            return
        }
        if successor?.url == url {   // 已排的 / 正在创建的就是这首，更新位置与跨轮计划即可
            successor?.index = nextIndex
            successor?.nextRound = nextRound
            return
        }
        dropSuccessor()
        let token = planToken
        successor = Successor(index: nextIndex, url: url, nextRound: nextRound)
        Task {
            let item = await Task.detached(priority: .userInitiated) { Self.makeItem(at: url) }.value
            guard token == planToken, let current = currentItem else { return }
            if player.currentItem === current, player.canInsert(item, after: current) {
                successor?.item = item
                player.insert(item, after: current)
                observeStatus(of: item, asCurrent: false)
            } else if player.currentItem == nil {   // 极短曲：当前曲已播完、队列空了，直接接上
                successor?.item = item
                player.insert(item, after: nil)
                observeStatus(of: item, asCurrent: false)
                if isPlaying { player.play() }
            }
            // 其余情况：期间已经换歌，新计划会自己准备
        }
    }

    /// 停掉当前播放、作废所有待播计划与 seek、清空系统队列。
    private func clearPlayerQueue() {
        seekToken += 1
        seeking = false
        planToken += 1
        currentItem = nil
        currentStatusObservation = nil
        successor = nil
        successorStatusObservation = nil
        failedSuccessorURL = nil
        player.pause()
        player.removeAllItems()
    }

    /// 摘掉已排的预排项，作废还在创建的计划。
    private func dropSuccessor() {
        planToken += 1
        successorStatusObservation = nil
        // 绝不删掉已变成 player.currentItem 的项（remove 正在播放的项等价于 advanceToNextItem）
        if let item = successor?.item, player.currentItem !== item { player.remove(item) }
        successor = nil
    }

    /// 观察 item 的失败状态（方案 §6 最小版：只认 .failed，不把 .unknown 当失败）。
    private func observeStatus(of item: AVPlayerItem, asCurrent: Bool) {
        let obs = item.observe(\.status, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in self?.checkFailedItems() }
        }
        if asCurrent {
            currentStatusObservation = obs
        } else {
            successorStatusObservation = obs
        }
        checkFailedItems()
    }

    /// 当前曲失败：暂停并清掉系统队列，保留业务队列；预排项失败：摘掉且不打断当前曲。
    private func checkFailedItems() {
        if let item = currentItem, item.status == .failed {
            Self.logger.error("当前曲播放失败: \(String(describing: item.error), privacy: .public)")
            clearPlayerQueue()
            isPlaying = false
            publishNowPlaying()
            return
        }
        if let item = successor?.item, item.status == .failed {
            Self.logger.error("预排下一首加载失败: \(String(describing: item.error), privacy: .public)")
            failedSuccessorURL = (item.asset as? AVURLAsset)?.url
            dropSuccessor()
        }
    }

    private func publishNowPlaying() {
        lastPublished = currentTime
        nowPlaying.publish(track: current, isPlaying: isPlaying, elapsed: currentTime, duration: duration)
    }
}
