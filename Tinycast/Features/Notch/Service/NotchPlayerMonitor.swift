import AppKit
import Observation

/// Follows the current player for the notch, which is on screen when no widget row is polling.
@MainActor
@Observable
final class NotchPlayerMonitor {
    private(set) var playback = PlayerService.Snapshot()
    /// Set only on playing → paused, so a player that was idle at launch never claims the notch.
    private(set) var pausedAt: Date?

    @ObservationIgnored var isOpen = false {
        didSet { if isOpen, !oldValue { watch() } }
    }
    @ObservationIgnored var onFailure: ((String) -> Void)?

    @ObservationIgnored private var polling: Task<Void, Never>?
    @ObservationIgnored private var command: Task<Void, Never>?
    @ObservationIgnored private var observers: [NotificationToken] = []
    /// Reads in a row that found no track while one was showing.
    @ObservationIgnored private var misses = 0

    isolated deinit {
        polling?.cancel()
        command?.cancel()
    }

    var track: PlayerService.Track? { playback.state.track }

    func start() {
        guard observers.isEmpty else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        observers = [
            observe(workspace, NSWorkspace.screensDidSleepNotification) { $0.pause() },
            observe(workspace, NSWorkspace.screensDidWakeNotification) { $0.watch() },
            // Both players announce changes; everything else is caught by the next read.
            observe(distributed, Notification.Name("com.apple.Music.playerInfo")) { $0.watch() },
            observe(distributed, Notification.Name("com.spotify.client.PlaybackStateChanged")) {
                $0.watch()
            }
        ]
        watch()
    }

    func stop() {
        observers = []
        pause()
        command?.cancel()
        command = nil
        playback = PlayerService.Snapshot()
        pausedAt = nil
        misses = 0
    }

    func perform(_ action: PlayerService.Command) {
        guard command == nil, let track else { return }
        guard track.commands.contains(action) else {
            if action == .toggle {
                NSRunningApplication(processIdentifier: track.target.pid)?.activate()
            }
            return
        }
        command = Task { [weak self] in
            do {
                try await PlayerService.send(action, for: track)
            } catch {
                if !Task.isCancelled { self?.onFailure?(error.localizedDescription) }
            }
            guard !Task.isCancelled, let self else { return }
            command = nil
            watch(after: track)
        }
    }

    private func pause() {
        polling?.cancel()
        polling = nil
    }

    /// Restarts the loop with a read, so a notification or an opening never waits out an interval.
    private func watch(after previous: PlayerService.Track? = nil) {
        polling?.cancel()
        polling = Task { [weak self] in
            var state = await PlayerService.refresh(after: previous)
            while !Task.isCancelled {
                guard let interval = await self?.adopt(state) else { return }
                try? await Task.sleep(for: interval, tolerance: .seconds(1))
                guard !Task.isCancelled else { return }
                state = await PlayerService.read()
            }
        }
    }

    /// The wait before the next read, or nil when this loop was replaced while the cover loaded.
    private func adopt(_ state: PlayerService.State) async -> Duration? {
        guard !Task.isCancelled else { return nil }
        // A read can time out or land between two songs, which looks the same as no player at all.
        if state.track == nil, let track, NotchTrackPolicy.holds(afterMisses: misses),
            NSRunningApplication(processIdentifier: track.target.pid)?.isTerminated == false
        {
            misses += 1
            return NotchTrackPolicy.missInterval
        }
        misses = 0
        let next = await playback.updating(to: state)
        guard !Task.isCancelled else { return nil }
        let wasPlaying = track?.playing == true
        playback = next
        if track?.playing != false {
            pausedAt = nil
        } else if wasPlaying {
            pausedAt = Date()
        }
        return NotchTrackPolicy.interval(playing: track?.playing == true, isOpen: isOpen)
    }

    private func observe(
        _ center: NotificationCenter, _ name: Notification.Name,
        _ handler: @escaping @MainActor (NotchPlayerMonitor) -> Void
    ) -> NotificationToken {
        NotificationToken(
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    handler(self)
                }
            }, center: center)
    }
}
