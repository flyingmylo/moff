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
    private(set) var queue: [Track] = []        // 实际播放顺序
    private(set) var currentIndex = 0
    private(set) var isPlaying = false
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0   // 当前 AVPlayerItem 的时长
    private(set) var context = "歌曲"           // 队列来源（所在列表的标题）
    /// 播放模式，默认列表循环。进随机只打乱「接下来」，切出随机恢复原顺序。
    var mode: PlayMode = .repeatAll { didSet { if (mode == .shuffle) != (oldValue == .shuffle) { applyShuffle() } } }

    /// 一首开始播放时回调（曲库记 playCount / lastPlayedAt）。
    var onTrackStarted: (@MainActor (Track) -> Void)?

    private let player = AVPlayer()
    private let nowPlaying = NowPlayingCoordinator()
    private var endTask: Task<Void, Never>?
    /// 上次把已播时间同步到锁屏的时刻（播放中每 5 秒一次）。
    private var lastPublished: Double = 0
    /// 未打乱时的顺序；关闭随机时按它恢复「接下来」的相对顺序。
    private var original: [Track] = []
    /// 每次 load 递增；item 在后台创建，回来时若已经换歌就丢弃。
    private var loadToken = 0
    /// 当前曲的 AVPlayerItem 是否已接到播放器上（没接上之前 play() 只记意图，不碰旧 item）。
    private var itemReady = false

    var current: Track? { queue.indices.contains(currentIndex) ? queue[currentIndex] : nil }

    init() {
        player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            MainActor.assumeIsolated {
                // 新 item 还没接上时，回调报的是旧曲进度，不能算到新曲头上。
                guard time.isNumeric, let self, self.itemReady else { return }
                self.currentTime = time.seconds
                if self.currentTime - self.lastPublished >= 5 { self.publishNowPlaying() }
            }
        }
        endTask = Task { [weak self] in
            for await note in NotificationCenter.default.notifications(named: AVPlayerItem.didPlayToEndTimeNotification) {
                guard let self else { return }
                guard note.object as? AVPlayerItem === self.player.currentItem else { continue }
                self.advance()
            }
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
        original = tracks
        context = title
        if mode == .shuffle { shuffleUpcoming() }
        load(index, autoplay: true)
    }

    /// 手动下一首：到队尾回第一首，并开始播放。
    func next() {
        guard !queue.isEmpty else { return }
        load((currentIndex + 1) % queue.count, autoplay: true)
    }

    /// 进度超过 3 秒回到开头，否则上一首（队首回队尾）。
    func previous() {
        guard !queue.isEmpty else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        load((currentIndex - 1 + queue.count) % queue.count, autoplay: true)
    }

    func jumpTo(_ index: Int) {
        guard queue.indices.contains(index) else { return }
        load(index, autoplay: true)
    }

    func seek(to seconds: Double) {
        guard itemReady else { return }
        currentTime = seconds
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        publishNowPlaying()
    }

    /// 从队列移除（原型 removeFromQueue）：移到当前曲前面则下标前移；移除当前曲则同下标接着播；删空则停止。
    func removeFromQueue(at index: Int) {
        guard queue.indices.contains(index) else { return }
        let track = queue.remove(at: index)
        if let i = original.firstIndex(where: { $0.id == track.id }) { original.remove(at: i) }
        if queue.isEmpty {
            stop()
        } else if index < currentIndex {
            currentIndex -= 1
        } else if index == currentIndex {
            load(min(currentIndex, queue.count - 1), autoplay: true)
        }
    }

    /// 曲库删歌时同步清队列：当前曲被删则同下标接着播（原来暂停就保持暂停），删空则停止。
    func removeTracks(with ids: Set<String>) {
        let currentID = current?.id
        queue.removeAll { ids.contains($0.id) }
        original.removeAll { ids.contains($0.id) }
        if queue.isEmpty {
            stop()
        } else if let currentID, !ids.contains(currentID), let i = queue.firstIndex(where: { $0.id == currentID }) {
            currentIndex = i
        } else {
            load(min(currentIndex, queue.count - 1), autoplay: isPlaying)
        }
    }

    /// 一曲自动播完：单曲循环重播当前曲，随机循环播完一遍重新洗牌从头播，列表循环到队尾回第一首。
    private func advance() {
        guard !queue.isEmpty else { return }
        if mode == .repeatOne {
            seek(to: 0)
            play()
            onTrackStarted?(queue[currentIndex])   // 每次重播都记一次，跨天循环时最近播放才是今天
        } else if currentIndex + 1 < queue.count {
            load(currentIndex + 1, autoplay: true)
        } else {
            if mode == .shuffle {
                var next = queue.shuffled()
                // 别让新一遍以刚播完的那首开头
                if next.count > 1, let last = current?.id, next[0].id == last,
                   let i = next.firstIndex(where: { $0.id != last }) {
                    next.swapAt(0, i)
                }
                queue = next
            }
            load(0, autoplay: true)
        }
    }

    private func stop() {
        loadToken += 1
        itemReady = false
        player.replaceCurrentItem(with: nil)
        currentIndex = 0
        currentTime = 0
        duration = 0
        isPlaying = false
        publishNowPlaying()
    }

    /// 随机只打乱「接下来」的部分，「已播放」保持真实。
    private func shuffleUpcoming() {
        guard currentIndex + 1 < queue.count else { return }
        queue = Array(queue[...currentIndex]) + queue[(currentIndex + 1)...].shuffled()
    }

    private func applyShuffle() {
        guard !queue.isEmpty else { return }
        if mode == .shuffle {
            shuffleUpcoming()
        } else {
            let played = Array(queue[...currentIndex])
            let upcoming = Set(queue[(currentIndex + 1)...].map(\.id))
            queue = played + original.filter { upcoming.contains($0.id) }
        }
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
        if autoplay {
            isPlaying = true
            onTrackStarted?(queue[index])
        }
        publishNowPlaying()
        let url = queue[index].url
        Task {
            let item = await Task.detached(priority: .userInitiated) { Self.makeItem(at: url) }.value
            guard token == loadToken else { return }
            itemReady = true
            player.replaceCurrentItem(with: item)
            if isPlaying { player.play() }
            let seconds = (try? await item.asset.load(.duration))?.seconds ?? 0
            if token == loadToken {
                duration = seconds.isFinite ? seconds : 0
                publishNowPlaying()
            }
        }
    }

    private func publishNowPlaying() {
        lastPublished = currentTime
        nowPlaying.publish(track: current, isPlaying: isPlaying, elapsed: currentTime, duration: duration)
    }
}
