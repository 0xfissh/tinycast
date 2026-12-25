import SwiftUI

struct NotchView: View {
    @Environment(NotchCoordinator.self) private var notch

    var body: some View {
        Group {
            if let layout = notch.layout {
                surface(layout)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        // The housing is black in both appearances, so its ink never follows Light.
        .environment(\.colorScheme, .dark)
        .motionScope()
    }

    private func surface(_ layout: NotchLayout) -> some View {
        let presentation = notch.presentation
        let size = layout.size(for: presentation)
        let shape = NotchShape(radius: presentation.isOpen ? Theme.Radius.panel : Theme.Radius.row)
        return ZStack(alignment: .top) {
            content(presentation, layout: layout)
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .background(shape.fill(Theme.Colors.notch))
        .clipShape(shape)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func content(_ presentation: NotchPresentation, layout: NotchLayout) -> some View {
        switch presentation {
        case .hidden:
            EmptyView()
        case .track:
            if let track = notch.player.track {
                NotchWings(presentation: presentation, layout: layout) {
                    PlayerArtwork(target: track.target, artwork: notch.player.playback.artwork, side: 18)
                } trailing: {
                    NotchWaveform(playing: track.playing).frame(width: 16, height: 12)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([track.title, track.artist].joined(separator: " · "))
                .transition(.opacity)
            }
        case .meeting:
            if let meeting = notch.meeting {
                NotchWings(presentation: presentation, layout: layout) {
                    SymbolImage(name: meeting.link?.provider.sfSymbol ?? "calendar", size: 12)
                } trailing: {
                    Text(notch.countdown(to: meeting))
                        .font(Theme.Typography.keyCap.monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([meeting.title, notch.countdown(to: meeting)].joined(separator: ", "))
                .transition(.opacity)
            }
        case .volume:
            if let volume = notch.volume {
                NotchWings(presentation: presentation, layout: layout) {
                    SymbolImage(
                        name: VolumeLevel.symbol(level: volume.level, muted: volume.muted), size: 12)
                } trailing: {
                    levelBar(volume)
                }
                .transition(.opacity)
            }
        case .open(let showsTrack, let showsMeeting):
            VStack(spacing: 0) {
                if showsTrack, let track = notch.player.track {
                    PlaybackContent(
                        track: track, active: true, span: 8, artwork: notch.player.playback.artwork
                    ) {
                        notch.player.perform($0)
                    }
                    .frame(height: NotchLayout.trackRow)
                }
                if showsMeeting, let meeting = notch.meeting {
                    NotchMeetingRow(meeting: meeting, countdown: notch.countdown(to: meeting)) {
                        notch.join(meeting)
                    }
                    .frame(height: NotchLayout.meetingRow)
                }
            }
            .padding(.top, layout.cutout.height)
            .padding(.horizontal, NotchLayout.flare + Theme.Spacing.xxl)
            .transition(.opacity)
        }
    }

    private func levelBar(_ volume: NotchCoordinator.Volume) -> some View {
        let fill = volume.muted ? 0 : VolumeLevel.clamped(volume.level)
        return GeometryReader { geometry in
            Capsule().fill(Theme.Colors.controlSurface)
                .overlay(alignment: .leading) {
                    Capsule().fill(Theme.Colors.textPrimary).frame(width: geometry.size.width * fill)
                }
        }
        .frame(height: Theme.Spacing.xs)
        .animation(.easeOut(duration: Theme.Duration.exit), value: fill)
        .accessibilityElement()
        .accessibilityLabel(
            volume.muted
                ? String(localized: "Muted") : VolumeLevel.percentage(volume.level, locale: .current))
    }
}

/// Content either side of the housing, which hides whatever is drawn between them.
private struct NotchWings<Leading: View, Trailing: View>: View {
    let presentation: NotchPresentation
    let layout: NotchLayout
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    var body: some View {
        let wing = NotchLayout.wing(for: presentation)
        HStack(spacing: 0) {
            leading
                .padding(.leading, Theme.Spacing.md)
                .frame(width: wing, alignment: .leading)
            Color.clear.frame(width: layout.cutout.width)
            trailing
                .padding(.trailing, Theme.Spacing.md)
                .frame(width: wing, alignment: .trailing)
        }
        .foregroundStyle(Theme.Colors.textPrimary)
        .frame(height: layout.cutout.height)
    }
}

private struct NotchMeetingRow: View {
    let meeting: MeetingEvent
    let countdown: String
    let join: () -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            if let tint = meeting.calendarColor { ColorDot(color: tint.color) }
            VStack(alignment: .leading, spacing: 0) {
                Text(meeting.title)
                    .font(Theme.Typography.bar)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(countdown)
                    .font(Theme.Typography.keyCap.monospacedDigit())
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .lineLimit(1)
            Spacer(minLength: Theme.Spacing.md)
            Button("Join", action: join)
                .buttonStyle(.modalAction(.standard, fillsWidth: false))
        }
    }
}
