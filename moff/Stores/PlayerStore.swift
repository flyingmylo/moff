import AVFoundation
import Observation

/// 封装单个 AVPlayer 与自管队列（HANDOFF §3.3）。
@MainActor
@Observable
final class PlayerStore {
    private(set) var queue: [Track] = []
    private(set) var currentIndex = 0
    private(set) var isPlaying = false
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0   // 当前 AVPlayerItem 的时长

    /// 一首开始播放时回调（曲库记 playCount / lastPlayedAt）。
    var onTrackStarted: (@MainActor (Track) -> Void)?

    private let player = AVPlayer()
    private var endTask: Task<Void, Never>?

    var current: Track? { queue.indices.contains(currentIndex) ? queue[currentIndex] : nil }

    init() {
        // 里程碑 1 先让真机出声（不受静音键影响）。会话、中断、锁屏在第 5 步统一处理。
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)

        player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            MainActor.assumeIsolated {
                if time.isNumeric { self?.currentTime = time.seconds }
            }
        }
        endTask = Task { [weak self] in
            for await note in NotificationCenter.default.notifications(named: AVPlayerItem.didPlayToEndTimeNotification) {
                guard let self else { return }
                guard note.object as? AVPlayerItem === self.player.currentItem else { continue }
                self.advance()
            }
        }
    }

    func toggle() { isPlaying ? pause() : play() }

    func play() {
        player.play()
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    /// 以所在列表为队列，从 index 开始播放（列表点即播）。
    func setQueue(_ tracks: [Track], startAt index: Int) {
        guard tracks.indices.contains(index) else { return }
        queue = tracks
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

    func seek(to seconds: Double) {
        currentTime = seconds
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
    }

    /// 自动播到队尾且未开循环：停在最后一首开头并暂停。
    private func advance() {
        if currentIndex + 1 < queue.count {
            load(currentIndex + 1, autoplay: true)
        } else {
            seek(to: 0)
            pause()
        }
    }

    private func load(_ index: Int, autoplay: Bool) {
        currentIndex = index
        currentTime = 0
        duration = 0
        let item = AVPlayerItem(url: queue[index].url)
        player.replaceCurrentItem(with: item)
        Task {
            let seconds = (try? await item.asset.load(.duration))?.seconds ?? 0
            if item === player.currentItem { duration = seconds.isFinite ? seconds : 0 }
        }
        if autoplay {
            play()
            onTrackStarted?(queue[index])
        }
    }
}
