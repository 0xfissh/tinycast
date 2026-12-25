import CoreGraphics
import Foundation
import Testing

@testable import Tinycast

@Suite("Notch")
struct NotchTests {
    private static let presentations: [NotchPresentation] = [
        .hidden, .track, .meeting, .volume, .open(track: true, meeting: false),
        .open(track: false, meeting: true), .open(track: true, meeting: true)
    ]

    private static let macBook = NotchLayout(
        screen: CGRect(x: 0, y: 0, width: 1512, height: 982), housingHeight: 32,
        leftWidth: 663, rightWidth: 664, menuBarHeight: 33)

    /// Left of and above the main display, so an origin mistake shows.
    private static let external = NotchLayout(
        screen: CGRect(x: -1920, y: 200, width: 1920, height: 1080), housingHeight: 0,
        leftWidth: nil, rightWidth: nil, menuBarHeight: 25)

    @Test func theHousingIsWhatTheMenuBarHalvesLeave() {
        #expect(Self.macBook.hasCutout)
        #expect(Self.macBook.cutout == CGRect(x: 663, y: 950, width: 185, height: 32))
    }

    @Test func aDisplayWithoutAHousingGetsACentredStandIn() {
        #expect(!Self.external.hasCutout)
        #expect(Self.external.cutout == CGRect(x: -1050, y: 1255, width: 180, height: 25))
    }

    @Test(arguments: [0, 200] as [CGFloat])
    func aHiddenMenuBarStillLeavesAUsableHeight(_ measured: CGFloat) {
        let layout = NotchLayout(
            screen: CGRect(x: 0, y: 0, width: 1920, height: 1080), housingHeight: 0,
            leftWidth: nil, rightWidth: nil, menuBarHeight: measured)
        #expect(layout.cutout.height == 24)
    }

    @Test func impossibleMenuBarHalvesFallBackToTheStandIn() {
        let layout = NotchLayout(
            screen: CGRect(x: 0, y: 0, width: 1512, height: 982), housingHeight: 32,
            leftWidth: 800, rightWidth: 800, menuBarHeight: 32)
        #expect(!layout.hasCutout)
        #expect(layout.cutout.width > 0)
    }

    @Test(arguments: presentations)
    func everyShapeHangsCentredFromTheTopEdge(_ presentation: NotchPresentation) {
        for layout in [Self.macBook, Self.external] {
            let frame = layout.frame(for: presentation)
            #expect(frame.midX == layout.cutout.midX)
            #expect(frame.maxY == layout.cutout.maxY)
            #expect(frame.width >= layout.cutout.width)
        }
    }

    @Test func atRestItHidesBehindTheHousingOrPastTheEdge() {
        #expect(Self.macBook.frame(for: .hidden) == Self.macBook.cutout)
        #expect(Self.external.frame(for: .hidden).height == 0)
    }

    @Test func eachOpenRowAddsItsOwnHeight() {
        let track = Self.macBook.size(for: .open(track: true, meeting: false)).height
        let meeting = Self.macBook.size(for: .open(track: false, meeting: true)).height
        let both = Self.macBook.size(for: .open(track: true, meeting: true)).height
        #expect(both - meeting == NotchLayout.trackRow)
        #expect(both - track == NotchLayout.meetingRow)
    }

    @Test func aLevelOutranksAMeetingAndAMeetingOutranksMusic() {
        func resolve(_ track: Bool, _ meeting: Bool, _ volume: Bool) -> NotchPresentation {
            .resolve(track: track, meeting: meeting, volume: volume, isOpen: false)
        }
        #expect(resolve(true, true, true) == .volume)
        #expect(resolve(true, true, false) == .meeting)
        #expect(resolve(true, false, false) == .track)
        #expect(resolve(false, false, false) == .hidden)
    }

    @Test func pointingAtItOpensOnlyWhenThereIsSomethingToOpen() {
        #expect(
            NotchPresentation.resolve(track: true, meeting: true, volume: true, isOpen: true)
                == .open(track: true, meeting: true))
        #expect(
            NotchPresentation.resolve(track: false, meeting: false, volume: true, isOpen: true) == .volume)
        #expect(
            NotchPresentation.resolve(track: false, meeting: false, volume: false, isOpen: true) == .hidden)
    }

    @Test func aPausedTrackLeavesAfterItsHoldUnlessTheNotchIsOpen() {
        let hold = NotchTrackPolicy.pausedHold
        #expect(NotchTrackPolicy.shows(playing: true, pausedFor: nil, isOpen: false))
        #expect(NotchTrackPolicy.shows(playing: false, pausedFor: hold - 1, isOpen: false))
        #expect(!NotchTrackPolicy.shows(playing: false, pausedFor: hold, isOpen: false))
        #expect(NotchTrackPolicy.shows(playing: false, pausedFor: hold * 10, isOpen: true))
    }

    @Test func aPlayerNeverSeenPlayingStaysOut() {
        #expect(!NotchTrackPolicy.shows(playing: false, pausedFor: nil, isOpen: false))
        #expect(!NotchTrackPolicy.shows(playing: false, pausedFor: nil, isOpen: true))
    }

    @Test func aSongOutlastsAFewFailedReads() {
        #expect(NotchTrackPolicy.holds(afterMisses: 0))
        #expect(NotchTrackPolicy.holds(afterMisses: NotchTrackPolicy.missLimit - 1))
        #expect(!NotchTrackPolicy.holds(afterMisses: NotchTrackPolicy.missLimit))
        #expect(
            NotchTrackPolicy.missInterval < NotchTrackPolicy.interval(playing: true, isOpen: true))
    }

    @Test func theQuieterTheNotchTheLessItAsks() {
        let open = NotchTrackPolicy.interval(playing: true, isOpen: true)
        let playing = NotchTrackPolicy.interval(playing: true, isOpen: false)
        let idle = NotchTrackPolicy.interval(playing: false, isOpen: false)
        #expect(open < playing)
        #expect(playing < idle)
    }

    @MainActor @Test func theSwitchIsOptInAndStaysOnThisMac() throws {
        let scratch = try ScratchDefaults("notch")
        let settings = AppSettings(defaults: scratch.defaults, domain: scratch.name)
        #expect(!settings.notchEnabled)
        settings.notchEnabled = true
        #expect(AppSettings(defaults: scratch.defaults, domain: scratch.name).notchEnabled)
        #expect(SettingsBackupCoverage.deliberatelyExcluded[AppSettingsKey.notchEnabled.rawValue] != nil)
    }
}
