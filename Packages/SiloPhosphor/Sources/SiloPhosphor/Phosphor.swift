import Foundation
import SiloCore

public enum TraceMode: Sendable, Equatable {
    case instant, persistence, beam
}

/// Per-surface history of opt-in vector strokes. Never samples blurred pixels.
public struct Phosphor: Sendable {
    public let halfLife: TimeInterval
    public let sweepDuration: TimeInterval
    private var mode: TraceMode = .instant
    private var scene = Scene(size: .zero)
    private var live: [String: Stroke] = [:]
    private var fading: [Trail] = []
    private var deadline: TimeInterval = 0

    public init(halfLife: TimeInterval = 0.05, sweepDuration: TimeInterval = 0.14) {
        self.halfLife = halfLife.isFinite ? max(0.001, halfLife) : 0.05
        self.sweepDuration = sweepDuration.isFinite ? max(0.001, sweepDuration) : 0.14
    }

    public func decay(after elapsed: TimeInterval) -> Double {
        exp2(-max(0, elapsed) / halfLife)
    }

    public func isAnimating(at time: TimeInterval) -> Bool { time < deadline }

    public mutating func update(_ next: Scene, mode: TraceMode, at now: TimeInterval) {
        if mode != self.mode || next.size != scene.size || mode == .instant {
            live.removeAll()
            fading.removeAll()
            deadline = 0
        }
        self.mode = mode
        scene = next
        guard mode != .instant else { return }
        fading.removeAll { now - $0.start >= halfLife * 8 }
        var previous = live
        live.removeAll(keepingCapacity: true)
        // Stagger a group of new contours without delaying typing or list updates.
        var delay: TimeInterval = 0
        for element in next.elements {
            guard let id = element.traceID else { continue }
            if let last = previous[id], last.element == element {
                live[id] = previous.removeValue(forKey: id)
                continue
            }
            guard let stroke = Stroke(element, at: now + delay) else { continue }
            live[id] = stroke
            deadline = max(deadline, stroke.start + (mode == .beam ? sweepDuration : 0) + halfLife * 8)
            // About one 120 Hz frame per contour, capped for dense keypads.
            if mode == .beam { delay = min(delay + 0.009, 0.18) }
        }
        for stroke in previous.values {
            // A reversal during a sweep only leaves the section that was actually lit.
            guard let visible = lit(stroke, at: now) else { continue }
            fading.append(Trail(element: stroke.element, primitive: visible.primitive,
                                intensity: visible.intensity, start: now))
            deadline = max(deadline, now + halfLife * 8)
        }
    }

    public mutating func frame(at now: TimeInterval) -> Scene {
        guard isAnimating(at: now) else {
            fading.removeAll()
            return scene
        }
        var frame = Scene(size: scene.size)
        for element in scene.elements {
            if let id = element.traceID, let stroke = live[id], stroke.element == element {
                guard let visible = lit(stroke, at: now) else { continue }
                frame.draw(visible.primitive, ink: element.ink, intensity: visible.intensity, clip: element.clip)
                // The short hot tip follows bends and never becomes a second trail.
                if mode == .beam, now < stroke.start + sweepDuration {
                    let end = stroke.length * ((now - stroke.start) / sweepDuration)
                    let start = max(0, end - min(10, stroke.length * 0.22))
                    frame.draw(stroke.segment(from: start, to: end, width: stroke.width + 1.1),
                               ink: .highlight, clip: element.clip)
                }
            } else {
                frame.draw(element.primitive, ink: element.ink, intensity: element.intensity,
                           typography: element.typography, clip: element.clip)
            }
        }
        for trail in fading {
            let intensity = trail.intensity * decay(after: now - trail.start)
            if intensity >= 1.0 / 256 {
                frame.draw(trail.primitive, ink: trail.element.ink, intensity: intensity, clip: trail.element.clip)
            }
        }
        return frame
    }

    private func lit(_ stroke: Stroke, at now: TimeInterval) -> (primitive: Primitive, intensity: Double)? {
        let elapsed = max(0, now - stroke.start)
        let duration = mode == .beam ? sweepDuration : 0
        let base = stroke.element.intensity
        let peak = min(1, base * 1.55)
        let intensity = base + (peak - base) * decay(after: elapsed - duration)
        guard elapsed < duration else { return (stroke.element.primitive, intensity) }
        guard elapsed > 0 else { return nil }
        return (stroke.segment(from: 0, to: stroke.length * (elapsed / duration), width: stroke.width), intensity)
    }
}

private struct Trail: Sendable {
    let element: Scene.Element
    let primitive: Primitive
    let intensity: Double
    let start: TimeInterval
}

private struct Stroke: Sendable {
    let element: Scene.Element
    let start: TimeInterval
    let points: [CGPoint]
    let width: CGFloat
    let length: CGFloat

    init?(_ element: Scene.Element, at time: TimeInterval) {
        self.element = element
        start = time
        switch element.primitive {
        case let .path(p, w) where p.count >= 2:
            points = p
            width = w
        case let .outline(r, w):
            points = [r.origin, CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY),
                      CGPoint(x: r.minX, y: r.maxY), r.origin]
            width = w
        default:
            return nil
        }
        length = zip(points, points.dropFirst()).reduce(CGFloat.zero) { sum, pair in
            sum + hypot(pair.1.x - pair.0.x, pair.1.y - pair.0.y)
        }
        guard length > 0, length.isFinite else { return nil }
    }

    func segment(from start: CGFloat, to end: CGFloat, width: CGFloat) -> Primitive {
        var offset: CGFloat = 0
        var lit: [CGPoint] = []
        for (a, b) in zip(points, points.dropFirst()) {
            let distance = hypot(b.x - a.x, b.y - a.y)
            guard distance > 0 else { continue }
            let next = offset + distance
            func point(_ position: CGFloat) -> CGPoint {
                let t = (position - offset) / distance
                return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
            if start < next {
                if lit.isEmpty { lit.append(point(max(start, offset))) }
                lit.append(end < next ? point(end) : b)
            }
            if end <= next { break }
            offset = next
        }
        return .path(lit, width: width)
    }
}
