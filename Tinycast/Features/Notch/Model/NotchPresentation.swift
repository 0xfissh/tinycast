import Foundation

/// What the notch shows; one shape at a time, so two callers can never stack.
enum NotchPresentation: Equatable, Sendable {
    case hidden
    case track
    case meeting
    case volume
    case open(track: Bool, meeting: Bool)

    var isOpen: Bool {
        if case .open = self { return true }
        return false
    }

    /// A level outranks both because it answers a key press; a due meeting outranks music.
    static func resolve(track: Bool, meeting: Bool, volume: Bool, isOpen: Bool) -> Self {
        if isOpen, track || meeting { return .open(track: track, meeting: meeting) }
        if volume { return .volume }
        if meeting { return .meeting }
        return track ? .track : .hidden
    }
}

/// When a track earns the notch, and how often the player is asked about it.
enum NotchTrackPolicy {
    /// Long enough to press play again, short enough that a paused player does not hold the notch.
    static let pausedHold: TimeInterval = 30

    /// `pausedFor` is nil for a player never seen playing, which has nothing to resume.
    static func shows(playing: Bool, pausedFor: TimeInterval?, isOpen: Bool) -> Bool {
        if playing { return true }
        guard let pausedFor else { return false }
        return isOpen || pausedFor < pausedHold
    }

    /// A song outlasts this many failed reads, asked again sooner than the usual interval.
    static let missLimit = 3
    static let missInterval = Duration.seconds(2)

    static func holds(afterMisses misses: Int) -> Bool { misses < missLimit }

    /// Each read starts a short-lived process, so only an open notch asks often.
    static func interval(playing: Bool, isOpen: Bool) -> Duration {
        if isOpen { return .seconds(3) }
        return playing ? .seconds(6) : .seconds(15)
    }
}
