import AppKit
import SwiftUI

/// Owns the notch: what it shows, the panel that shows it, and the player it follows.
@MainActor
@Observable
final class NotchCoordinator {
    struct Volume: Equatable {
        let level: Double
        let muted: Bool
    }

    let player = NotchPlayerMonitor()
    private(set) var layout: NotchLayout?
    private(set) var presentation = NotchPresentation.hidden
    private(set) var volume: Volume?
    private var isOpen = false {
        didSet { player.isOpen = isOpen }
    }

    private unowned let core: AppCore
    @ObservationIgnored private var panel: NotchPanel?
    @ObservationIgnored private var screenObserver: NotificationToken?
    @ObservationIgnored private var pointer: Task<Void, Never>?
    @ObservationIgnored private var dwell: Task<Void, Never>?

    init(core: AppCore) {
        self.core = core
        player.onFailure = { [weak core] in core?.showMessage($0, tone: .danger) }
    }

    /// The meeting the launcher's join card shows, so the two can never disagree.
    var meeting: MeetingEvent? { core.calendarCoordinator.cardedMeeting }

    func countdown(to meeting: MeetingEvent) -> String {
        UpcomingWindow.countdown(to: meeting.start, now: core.meetingClock.now, locale: .current)
    }

    func applyEnabled() {
        guard core.settings.notchEnabled else { return stop() }
        guard panel == nil else { return }
        let host = NotchHostingView(rootView: NotchView().environment(self))
        host.onPointer = { [weak self] in self?.pointerMoved(inside: $0) }
        panel = NotchPanel(content: host)
        screenObserver = NotificationToken(
            NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.measure() }
            }, center: .default)
        measure()
        player.start()
        observeContent()
    }

    func stop() {
        guard let panel else { return }
        screenObserver = nil
        pointer?.cancel()
        dwell?.cancel()
        player.stop()
        volume = nil
        isOpen = false
        presentation = .hidden
        layout = nil
        panel.orderOut(nil)
        panel.contentView = nil
        self.panel = nil
    }

    /// False when the notch cannot be seen from here, so the caller's own HUD still answers.
    func show(_ audio: SystemActionFeedback.Audio) -> Bool {
        guard case .output(let level, let muted) = audio, let panel, !isOpen,
            let screen = Self.screen(), NSScreen.underCursor == screen
        else { return false }
        volume = Volume(level: level, muted: muted)
        settle()
        guard panel.isOnActiveSpace else {
            volume = nil
            settle()
            return false
        }
        dwell?.cancel()
        dwell = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Theme.Duration.volumeHUD))
            guard !Task.isCancelled else { return }
            self?.volume = nil
        }
        return true
    }

    func join(_ meeting: MeetingEvent) {
        isOpen = false
        core.calendarCoordinator.join(meeting)
    }

    // MARK: - Content

    /// Fires synchronously on main before the write lands, so the task re-arms, then applies.
    private func observeContent() {
        guard panel != nil else { return }
        withObservationTracking {
            _ = wanted
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeContent() }
        }
        settle()
    }

    private var wanted: NotchPresentation {
        let track = player.track
        return .resolve(
            track: track != nil
                && NotchTrackPolicy.shows(
                    playing: track?.playing == true,
                    pausedFor: player.pausedAt.map { Date().timeIntervalSince($0) }, isOpen: isOpen),
            meeting: meeting != nil, volume: volume != nil, isOpen: isOpen)
    }

    /// The window takes the larger of both sizes while SwiftUI animates between them.
    private func settle() {
        guard let panel, let layout else { return }
        let next = wanted
        if next == .hidden, isOpen { isOpen = false }
        // A row leaving can pull the edge from under a still pointer, which sends no exit.
        if isOpen, !pointerIsInside { pointerMoved(inside: false) }
        guard next != presentation else { return }
        let target = layout.frame(for: next)
        panel.setFrame(panel.isVisible ? panel.frame.union(target) : target, display: true)
        if !panel.isVisible { panel.orderFrontRegardless() }
        withAnimation(Self.animation(opening: next.isOpen)) {
            presentation = next
        } completion: { [weak self] in
            self?.fitPanel()
        }
    }

    private func fitPanel() {
        guard let panel, let layout else { return }
        guard presentation != .hidden else { return panel.orderOut(nil) }
        panel.setFrame(layout.frame(for: presentation), display: true)
    }

    private static func animation(opening: Bool) -> Animation {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            return .easeInOut(duration: Theme.Duration.enter)
        }
        return opening ? Theme.NotchMotion.grow : Theme.NotchMotion.settle
    }

    // MARK: - Pointer

    /// Both waits are deliberate: a pass toward a menu must not open it, nor a slip close it.
    private func pointerMoved(inside: Bool) {
        pointer?.cancel()
        guard inside != isOpen else { return }
        pointer = Task { [weak self] in
            let delay = inside ? Theme.Duration.notchOpenDelay : Theme.Duration.notchCloseDelay
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self, pointerIsInside == inside else { return }
            isOpen = inside
        }
    }

    private var pointerIsInside: Bool {
        // NSMouseInRect, not `contains`: a pointer thrown at the top edge rests on the rect's maxY.
        guard let panel else { return false }
        return NSMouseInRect(NSEvent.mouseLocation, panel.frame, false)
    }

    // MARK: - Display

    private func measure() {
        guard let screen = Self.screen() else { return }
        layout = NotchLayout(
            screen: screen.frame, housingHeight: screen.safeAreaInsets.top,
            leftWidth: screen.auxiliaryTopLeftArea?.width,
            rightWidth: screen.auxiliaryTopRightArea?.width,
            menuBarHeight: screen.frame.maxY - screen.visibleFrame.maxY)
        fitPanel()
    }

    /// The built-in display's own notch when there is one, otherwise the menu-bar display.
    private static func screen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.primary
    }
}
