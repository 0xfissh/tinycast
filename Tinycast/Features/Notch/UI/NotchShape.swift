import SwiftUI

/// The housing's outline: a flush top that flares outward and continuous bottom corners.
/// Adapted from Veylit's `IslandShape` (MIT, see NOTICE.md).
struct NotchShape: Shape {
    var radius: CGFloat

    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    /// How far the smooth corner runs along each edge, and how close its controls sit to it.
    private static let reach: CGFloat = 1.18
    private static let control: CGFloat = 0.34

    func path(in rect: CGRect) -> Path {
        // Growing out of the top edge starts at no height, where the flare has to vanish too.
        let flare = min(NotchLayout.flare, rect.height / 2, rect.width / 4)
        let left = rect.minX + flare
        let right = rect.maxX - flare
        let corner = max(0, min(radius * Self.reach, (right - left) / 2, rect.height - flare))
        let inset = corner / Self.reach * Self.control

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: left, y: rect.minY + flare), control: CGPoint(x: left, y: rect.minY))
        path.addLine(to: CGPoint(x: left, y: rect.maxY - corner))
        path.addCurve(
            to: CGPoint(x: left + corner, y: rect.maxY),
            control1: CGPoint(x: left, y: rect.maxY - inset),
            control2: CGPoint(x: left + inset, y: rect.maxY))
        path.addLine(to: CGPoint(x: right - corner, y: rect.maxY))
        path.addCurve(
            to: CGPoint(x: right, y: rect.maxY - corner),
            control1: CGPoint(x: right - inset, y: rect.maxY),
            control2: CGPoint(x: right, y: rect.maxY - inset))
        path.addLine(to: CGPoint(x: right, y: rect.minY + flare))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: right, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
