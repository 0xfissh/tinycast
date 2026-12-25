import CoreGraphics

/// Where the notch sits on one display and how large each presentation is.
struct NotchLayout: Equatable, Sendable {
    /// The camera housing, or a stand-in of the same proportions, in screen coordinates.
    let cutout: CGRect
    let hasCutout: Bool

    /// How far the top edge flares past the body on each side, as the housing's own corners do.
    static let flare: CGFloat = 7
    static let openWidth: CGFloat = 380
    static let trackRow: CGFloat = 60
    static let meetingRow: CGFloat = 44
    static let openInset: CGFloat = 12
    private static let standInWidth: CGFloat = 180
    private static let menuBarHeights: ClosedRange<CGFloat> = 20...44
    private static let standInHeight: CGFloat = 24

    /// `leftWidth` and `rightWidth` are the menu bar's halves beside the housing, nil without one.
    init(
        screen: CGRect, housingHeight: CGFloat, leftWidth: CGFloat?, rightWidth: CGFloat?,
        menuBarHeight: CGFloat
    ) {
        if housingHeight > 0, let leftWidth, let rightWidth, leftWidth + rightWidth < screen.width {
            hasCutout = true
            cutout = CGRect(
                x: screen.minX + leftWidth, y: screen.maxY - housingHeight,
                width: screen.width - leftWidth - rightWidth, height: housingHeight)
        } else {
            hasCutout = false
            // An auto-hidden menu bar measures zero, and a stand-in still needs a height.
            let height = Self.menuBarHeights.contains(menuBarHeight) ? menuBarHeight : Self.standInHeight
            cutout = CGRect(
                x: screen.midX - Self.standInWidth / 2, y: screen.maxY - height,
                width: Self.standInWidth, height: height)
        }
    }

    /// The room each side of the housing; both sides match so the shape stays centred on it.
    static func wing(for presentation: NotchPresentation) -> CGFloat {
        switch presentation {
        case .hidden, .open: 0
        case .track: 36
        case .meeting: 76
        case .volume: 64
        }
    }

    /// Hidden tucks behind the housing, or up past the screen's edge where there is none.
    func size(for presentation: NotchPresentation) -> CGSize {
        switch presentation {
        case .hidden:
            return CGSize(width: cutout.width, height: hasCutout ? cutout.height : 0)
        case .track, .meeting, .volume:
            return CGSize(
                width: cutout.width + (Self.wing(for: presentation) + Self.flare) * 2,
                height: cutout.height)
        case .open(let track, let meeting):
            return CGSize(
                width: max(Self.openWidth, cutout.width) + Self.flare * 2,
                height: cutout.height + (track ? Self.trackRow : 0) + (meeting ? Self.meetingRow : 0)
                    + Self.openInset)
        }
    }

    /// Hung from the screen's top edge, so a taller presentation only grows downward.
    func frame(for presentation: NotchPresentation) -> CGRect {
        let size = size(for: presentation)
        return CGRect(
            x: cutout.midX - size.width / 2, y: cutout.maxY - size.height,
            width: size.width, height: size.height)
    }
}
