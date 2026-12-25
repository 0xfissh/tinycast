import AppKit
import SwiftUI
import Testing

@testable import Tinycast

/// CI only: draws every notch state on one sheet. The workflow opens the setters this needs.
@MainActor
struct NotchPreviewTests {
    @Test func drawTheSheet() async throws {
        let states: [(String, NotchPresentation, CGFloat)] = [
            ("Song", .track, 44), ("Meeting", .meeting, 44), ("Volume", .volume, 44),
            ("Open: song", .open(track: true, meeting: false), 120),
            ("Open: meeting", .open(track: false, meeting: true), 104),
            ("Open: both", .open(track: true, meeting: true), 164)
        ]
        var notches: [NotchCoordinator] = []
        for state in states { notches.append(await notch(state.1)) }
        let sheet = VStack(alignment: .leading, spacing: 14) {
            ForEach(states.indices, id: \.self) { index in
                Text(verbatim: states[index].0).font(.caption).foregroundStyle(.black)
                NotchView().environment(notches[index]).frame(width: 460, height: states[index].2)
                    .background(Color(red: 0.62, green: 0.74, blue: 0.86))
            }
        }
        .padding(16).background(.white).environment(\.colorScheme, .light)
        let host = NSHostingView(rootView: sheet)
        host.setFrameSize(host.fittingSize)
        let window = NSWindow(
            contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        try await Task.sleep(for: .seconds(1))
        host.layoutSubtreeIfNeeded()
        let size = host.bounds.size
        let image = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        image.size = size
        host.cacheDisplay(in: host.bounds, to: image)
        let png = try #require(image.representation(using: .png, properties: [:]))
        try png.write(to: URL(filePath: "/tmp/notch-sheet.png"))
        window.close()
    }

    private func notch(_ presentation: NotchPresentation) async -> NotchCoordinator {
        let notch = NotchCoordinator(core: .shared)
        notch.layout = NotchLayout(
            screen: CGRect(x: 0, y: 0, width: 1512, height: 982), housingHeight: 32,
            leftWidth: 663, rightWidth: 664, menuBarHeight: 33)
        let track = PlayerService.Track(
            target: .init(player: .music, pid: getpid()), title: "Example Song Title",
            artist: "Example Artist", playing: true, position: 72, duration: 214, observed: Date())
        notch.player.playback = await PlayerService.Snapshot().updating(to: .track(track)) { @Sendable _ in
            Self.cover()
        }
        notch.meeting = MeetingEvent(
            id: "1", title: "Design Review", start: Date(timeIntervalSinceNow: 290),
            end: Date(timeIntervalSinceNow: 2000), isAllDay: false, isDeclined: false, calendarID: "1",
            calendarName: "Work", calendarColor: .init(red: 0.2, green: 0.6, blue: 1), calendarItemID: "1",
            link: URL(string: "https://zoom.us/j/1").map {
                MeetingLink(provider: .zoom, url: $0, account: nil)
            })
        notch.volume = .init(level: 0.6, muted: false)
        notch.presentation = presentation
        return notch
    }

    private nonisolated static func cover() -> CGImage? {
        let context = CGContext(
            data: nil, width: 112, height: 112, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.setFillColor(CGColor(red: 0.95, green: 0.45, blue: 0.3, alpha: 1))
        context?.fill(CGRect(x: 0, y: 0, width: 112, height: 112))
        context?.setFillColor(CGColor(red: 0.98, green: 0.8, blue: 0.4, alpha: 1))
        context?.fillEllipse(in: CGRect(x: 26, y: 26, width: 60, height: 60))
        return context?.makeImage()
    }
}
