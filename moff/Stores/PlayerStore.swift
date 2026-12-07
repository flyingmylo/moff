import AVFoundation
import Observation

/// 封装单个 AVPlayer 与自管队列（HANDOFF §3.3）。
@MainActor
@Observable
final class PlayerStore {
    private(set) var queue: [Track]
    private(set) var currentIndex: Int
    private(set) var isPlaying = false
    private(set) var currentTime: Double = 0

    private let player = AVPlayer()
    private var endTask: Task<Void, Never>?

    var current: Track? { queue.indices.contains(currentIndex) ? queue[currentIndex] : nil }

    init(queue: [Track]) {
        self.queue = queue
        self.currentIndex = 0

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
        load(currentIndex, autoplay: false)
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

    /// 手动下一首：到队尾回第一首，并开始播放。
    func next() {
        load((currentIndex + 1) % queue.count, autoplay: true)
    }

    /// 进度超过 3 秒回到开头，否则上一首（队首回队尾）。
    func previous() {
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
        player.replaceCurrentItem(with: queue[index].url.map { AVPlayerItem(url: $0) })
        if autoplay { play() }
    }
}
