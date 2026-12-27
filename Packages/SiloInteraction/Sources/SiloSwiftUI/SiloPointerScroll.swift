#if os(iOS)
import SiloInteraction
import SwiftUI
import UIKit

extension View {
    /// Receives trackpad and wheel scrolling in local points, leaving clicks and touch drags to the view.
    /// The action receives the phase, the initial pointer position and the cumulative translation.
    public func siloPointerScroll(accepts: @escaping (CGPoint) -> Bool = { _ in true },
                                  action: @escaping (SiloDrag.Phase, CGPoint, CGSize) -> Void) -> some View {
        overlay {
            PointerScroll(accepts: accepts, action: action)
                .accessibilityHidden(true)
        }
    }
}

private struct PointerScroll: UIViewRepresentable {
    let accepts: (CGPoint) -> Bool
    let action: (SiloDrag.Phase, CGPoint, CGSize) -> Void

    func makeUIView(context: Context) -> Receiver { Receiver(input: self) }

    func updateUIView(_ view: Receiver, context: Context) {
        view.input = self
    }

    final class Receiver: UIView {
        var input: PointerScroll
        private var start = CGPoint.zero
        private var pointer = CGPoint.zero

        init(input: PointerScroll) {
            self.input = input
            super.init(frame: .zero)
            let pan = UIPanGestureRecognizer(target: self, action: #selector(scroll))
            pan.allowedScrollTypesMask = .all
            pan.allowedTouchTypes = []
            addGestureRecognizer(pan)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        // Hit test only the scroll event, so native buttons and editors remain interactive.
        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            guard event?.type == .scroll, super.point(inside: point, with: event),
                  input.accepts(point) else { return false }
            // On Mac, pan.location already includes the first scroll delta at .began.
            // A single large wheel step can put that location outside the viewport.
            pointer = point
            return true
        }

        @objc private func scroll(_ pan: UIPanGestureRecognizer) {
            let phase: SiloDrag.Phase
            switch pan.state {
            case .began:
                start = pointer
                phase = .began
            case .changed: phase = .changed
            case .ended: phase = .ended
            case .failed, .cancelled: phase = .cancelled
            default: return
            }
            let translation = pan.translation(in: self)
            input.action(phase, start, CGSize(width: translation.x, height: translation.y))
        }
    }
}
#endif
