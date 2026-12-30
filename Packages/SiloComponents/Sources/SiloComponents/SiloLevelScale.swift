import Foundation
import SiloCore

/// Discrete horizontal level. The host owns the value and the enclosing row's hit region.
public struct SiloLevelScale: Sendable {
    public let steps: Int
    public let gap: CGFloat

    public init(steps: Int, gap: CGFloat = 3) {
        precondition(steps > 0 && gap.isFinite && gap >= 0)
        self.steps = steps
        self.gap = gap
    }

    /// Includes both endpoints. Outside the track the host can handle minus/plus actions.
    public func step(atX x: CGFloat, in track: CGRect) -> Int? {
        guard !track.isEmpty, track.width.isFinite, x.isFinite,
              x >= track.minX, x <= track.maxX else { return nil }
        return Int(((x - track.minX) / track.width * CGFloat(steps)).rounded())
    }

    public func bar(level: Double, in track: CGRect, on: Ink = .phosphor, off: Ink = .background,
                    rounding: FloatingPointRoundingRule = .toNearestOrAwayFromZero) -> some SiloComponent {
        Bar(scale: self, track: track, level: level, on: on, off: off, rounding: rounding)
    }

    private struct Bar: SiloComponent {
        let scale: SiloLevelScale
        let track: CGRect
        let level: Double
        let on: Ink
        let off: Ink
        let rounding: FloatingPointRoundingRule

        func render(in layout: inout SiloLayout) {
            guard !track.isEmpty, track.width.isFinite else { return }
            let pitch = track.width / CGFloat(scale.steps)
            let width = pitch - min(scale.gap, pitch / 2)
            let fraction = level.isFinite ? min(1, max(0, level)) : 0
            let steps = Double(scale.steps)
            var lit = Int((fraction * steps).rounded(rounding))
            // Multiplication can put an exact fraction just below its step (29/100),
            // or promote the previous representable value onto the threshold.
            if rounding == .down || rounding == .towardZero {
                if lit < scale.steps, fraction >= Double(lit + 1) / steps {
                    lit += 1
                } else if lit > 0, fraction < Double(lit) / steps {
                    lit -= 1
                }
            }
            for i in 0..<scale.steps {
                let rect = CGRect(x: track.minX + CGFloat(i) * pitch, y: track.minY, width: width, height: track.height)
                layout.draw(.fill(rect), ink: i < lit ? on : off)
            }
        }
    }
}
