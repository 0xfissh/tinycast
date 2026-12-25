import AppKit
import SwiftUI

/// Covers the camera housing: never key, above the menu bar, and only as large as what it draws.
final class NotchPanel: NSPanel {
    init(content: NSView) {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
            defer: false)
        isOpaque = false
        backgroundColor = .clear
        // The shape reads as part of the display, and a shadow would lift it off.
        hasShadow = false
        level = .notch
        hidesOnDeactivate = false
        animationBehavior = .none
        allowsToolTipsWhenApplicationIsInactive = true
        // Full-screen Spaces are left alone, so nothing has to watch for a video going full screen.
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        isReleasedWhenClosed = false
        isRestorable = false
        contentView = content
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// AppKit would otherwise push the window down, out of the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Reports the pointer through a tracking area, so nothing watches the mouse while it is elsewhere.
final class NotchHostingView<Content: View>: NSHostingView<Content> {
    var onPointer: ((_ inside: Bool) -> Void)?
    private var tracking: NSTrackingArea?

    required init(rootView: Content) {
        super.init(rootView: rootView)
        // The panel owns its frame, and the housing's safe area is the very place to draw.
        sizingOptions = []
        safeAreaRegions = []
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// The panel is never key, so without this the first click would only be swallowed.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        guard tracking == nil else { return }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        if event.trackingArea === tracking { onPointer?(true) }
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        if event.trackingArea === tracking { onPointer?(false) }
    }
}
