import SwiftUI

/// Bars that move while audio plays. Core Animation loops them, so the app draws no frames.
/// Adapted from Veylit's `Waveform` (MIT, see NOTICE.md).
struct NotchWaveform: NSViewRepresentable {
    let playing: Bool

    func makeNSView(context: Context) -> NotchWaveformView { NotchWaveformView() }

    func updateNSView(_ view: NotchWaveformView, context: Context) {
        view.setAnimating(playing && !context.environment.accessibilityReduceMotion)
    }
}

final class NotchWaveformView: NSView {
    private static let key = "wave"
    private static let rest: CGFloat = 0.3
    private static let barWidth: CGFloat = 2
    /// Each bar's own path and pace, so the four never fall into step.
    private static let patterns: [[CGFloat]] = [
        [0.35, 1, 0.5, 0.85, 0.35], [0.6, 0.3, 0.95, 0.45, 0.6],
        [0.3, 0.75, 0.4, 1, 0.3], [0.8, 0.45, 0.7, 0.3, 0.8]
    ]

    private let bars = NotchWaveformView.patterns.map { _ in CALayer() }
    private var isAnimating = false

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        for bar in bars {
            bar.backgroundColor = NSColor.white.cgColor
            bar.cornerRadius = Self.barWidth / 2
            bar.transform = CATransform3DMakeScale(1, Self.rest, 1)
            layer?.addSublayer(bar)
        }
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        let step = (bounds.width - Self.barWidth) / CGFloat(max(1, bars.count - 1))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, bar) in bars.enumerated() {
            bar.bounds = CGRect(x: 0, y: 0, width: Self.barWidth, height: bounds.height)
            bar.position = CGPoint(x: Self.barWidth / 2 + CGFloat(index) * step, y: bounds.midY)
        }
        CATransaction.commit()
    }

    func setAnimating(_ animating: Bool) {
        guard animating != isAnimating else { return }
        isAnimating = animating
        for (index, bar) in bars.enumerated() {
            guard animating else {
                bar.removeAnimation(forKey: Self.key)
                continue
            }
            let wave = CAKeyframeAnimation(keyPath: "transform.scale.y")
            wave.values = Self.patterns[index]
            wave.calculationMode = .cubic
            wave.duration = 0.95 + Double(index) * 0.18
            wave.repeatCount = .infinity
            // The panel leaves the screen between songs, which would drop the loop.
            wave.isRemovedOnCompletion = false
            bar.add(wave, forKey: Self.key)
        }
    }
}
