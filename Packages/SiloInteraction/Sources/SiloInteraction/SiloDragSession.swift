import CoreGraphics
import Foundation
import SiloComponents

/// Routes a single recognized drag. Keep one session per gesture recognizer.
public struct SiloDragSession: Sendable {
    private struct Capture: Sendable {
        let target: SiloLayout.Target
        let source: SiloDrag.Source
        let start: CGPoint
        var translation: CGSize

        func event(_ phase: SiloDrag.Phase, velocity: CGSize = .zero) -> SiloEvent {
            .drag(id: target.id, value: SiloDrag(phase: phase, source: source, frame: target.frame,
                                                 start: start, translation: translation, velocity: velocity))
        }

        func isValid(in map: SiloInteractionMap) -> Bool {
            map.targets.contains {
                $0.id == target.id && $0.role == .scroll && $0.frame == target.frame &&
                    $0.scrollContainerID == target.scrollContainerID
            }
        }
    }

    private enum State: Sendable {
        case idle
        case captured(Capture)
        case ignored
    }

    private var state = State.idle
    private let source: SiloDrag.Source

    public init(source: SiloDrag.Source = .direct) {
        self.source = source
    }

    /// The first recognized sample selects a viewport once, even if the finger leaves its bounds.
    public mutating func changed(from start: CGPoint, translation: CGSize, in map: SiloInteractionMap) -> SiloEvent? {
        guard translation.width.isFinite, translation.height.isFinite else { return invalidate() }
        switch state {
        case .idle:
            guard let target = map.hitTest(start, for: .scroll) else {
                state = .ignored
                return nil
            }
            let capture = Capture(target: target, source: source, start: start, translation: translation)
            state = .captured(capture)
            return capture.event(.began)
        case .captured(var capture):
            guard capture.isValid(in: map) else { return invalidate() }
            capture.translation = translation
            state = .captured(capture)
            return capture.event(.changed)
        case .ignored:
            return nil
        }
    }

    /// Ends the gesture using the recognizer's final translation, which can differ from its last update.
    /// Missing or invalid velocity preserves the final position without starting momentum.
    public mutating func ended(translation: CGSize, velocity: CGSize = .zero, in map: SiloInteractionMap) -> SiloEvent? {
        defer { state = .idle }
        guard case .captured(var capture) = state else { return nil }
        guard capture.isValid(in: map), translation.width.isFinite, translation.height.isFinite else {
            return capture.event(.cancelled)
        }
        capture.translation = translation
        let valid = velocity.width.isFinite && velocity.height.isFinite
        return capture.event(.ended, velocity: valid ? velocity : .zero)
    }

    /// A removed or resized viewport cancels once. Ignore further samples until the recognizer ends.
    public mutating func reconcile(in map: SiloInteractionMap) -> SiloEvent? {
        guard case .captured(let capture) = state, !capture.isValid(in: map) else { return nil }
        return invalidate()
    }

    /// Call when the system cancels the gesture or the surface disappears.
    public mutating func cancel() -> SiloEvent? {
        defer { state = .idle }
        guard case .captured(let capture) = state else { return nil }
        return capture.event(.cancelled)
    }

    private mutating func invalidate() -> SiloEvent? {
        defer { state = .ignored }
        guard case .captured(let capture) = state else { return nil }
        return capture.event(.cancelled)
    }
}
