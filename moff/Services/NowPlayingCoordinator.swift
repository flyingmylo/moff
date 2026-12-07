import AVFoundation
import MediaPlayer
import UIKit

/// AVAudioSession、中断 / 拔耳机、锁屏与控制中心（HANDOFF §3.3）。
/// 远程命令由 PlayerStore 在初始化后接上。
@MainActor
final class NowPlayingCoordinator {
    var onPlay: @MainActor () -> Void = {}
    var onPause: @MainActor () -> Void = {}
    var onToggle: @MainActor () -> Void = {}
    var onNext: @MainActor () -> Void = {}
    var onPrevious: @MainActor () -> Void = {}
    var onSeek: @MainActor (Double) -> Void = { _ in }
    /// 封面就绪后调用，调用方应以新的已播时间重发一次。
    var onArtworkReady: @MainActor () -> Void = {}

    private var trackID: String?
    private var isPlaying = false
    private var resumeAfterInterruption = false
    private var info: [String: Any] = [:]
    private var artworkTask: Task<Void, Never>?
    private var observers: [NotificationCenter.ObservationToken] = []

    init() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        Task { _ = try? await session.activate(options: []) }

        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [self] _ in dispatch { $0.onPlay() }; return .success }
        center.pauseCommand.addTarget { [self] _ in dispatch { $0.onPause() }; return .success }
        center.togglePlayPauseCommand.addTarget { [self] _ in dispatch { $0.onToggle() }; return .success }
        center.nextTrackCommand.addTarget { [self] _ in dispatch { $0.onNext() }; return .success }
        center.previousTrackCommand.addTarget { [self] _ in dispatch { $0.onPrevious() }; return .success }
        center.changePlaybackPositionCommand.addTarget { [self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let seconds = event.positionTime
            dispatch { $0.onSeek(seconds) }
            return .success
        }

        // iOS 27 的新会话通知：被系统中断时会话变为非活跃；之后系统给出是否建议恢复的通知。
        observers.append(NotificationCenter.default.addObserver(of: AVAudioSession.self, for: .didBecomeInactive) { [weak self] message in
            self?.handleDeactivation(message.deactivationResult)
        })
        observers.append(NotificationCenter.default.addObserver(of: AVAudioSession.self, for: .resumptionRecommendation) { [weak self] message in
            self?.handleResumption(message.recommendation)
        })
        Task { [weak self] in
            for await note in NotificationCenter.default.notifications(named: AVAudioSession.routeChangeNotification) {
                guard let self, note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { continue }
                self.onPause()
            }
        }
    }

    /// 把播放状态写到锁屏 / 控制中心；换曲时重建信息并异步补封面。每次状态变化都调，系统按速率自己推算进度。
    func publish(track: Track?, isPlaying: Bool, elapsed: Double, duration: Double) {
        self.isPlaying = isPlaying
        let center = MPNowPlayingInfoCenter.default()
        guard let track else {
            trackID = nil
            artworkTask?.cancel()
            info = [:]
            center.nowPlayingInfo = nil
            return
        }
        if track.id != trackID {
            trackID = track.id
            info = [MPMediaItemPropertyTitle: track.title,
                    MPMediaItemPropertyArtist: track.artist,
                    MPMediaItemPropertyAlbumTitle: track.album]
            loadArtwork(named: track.artwork, for: track.id)
        }
        info[MPMediaItemPropertyPlaybackDuration] = duration
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        center.nowPlayingInfo = info
    }

    /// 命令中心不保证在主线程回调，统一跳回主线程再执行。
    private func dispatch(_ action: @escaping (NowPlayingCoordinator) -> Void) {
        Task { @MainActor in action(self) }
    }

    /// 系统中断（来电、其他 App 占用音频等）：记住是否在播，然后暂停。自己从不停用会话，appDeactivated 忽略。
    private func handleDeactivation(_ result: AVAudioSession.DeactivationResult) {
        guard case .systemInterruption = result else { return }
        resumeAfterInterruption = isPlaying
        onPause()
    }

    /// 系统建议恢复且中断前正在播才恢复。
    private func handleResumption(_ recommendation: AVAudioSession.ResumptionRecommendation) {
        guard recommendation == .shouldResume, resumeAfterInterruption else { return }
        resumeAfterInterruption = false
        Task {
            _ = try? await AVAudioSession.sharedInstance().activate(options: [])
            onPlay()
        }
    }

    private func loadArtwork(named name: String?, for id: String) {
        artworkTask?.cancel()
        info[MPMediaItemPropertyArtwork] = nil
        guard let name else { return }
        artworkTask = Task {
            guard let image = await ArtworkCache.image(named: name, maxPixel: 600) else { return }
            guard !Task.isCancelled, id == trackID else { return }
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: CGSize(width: 600, height: 600)) { _ in image }
            onArtworkReady()
        }
    }
}
