import CoreGraphics

/// A stationary pattern inside luminous type. Distances are in scene points.
public struct GlyphLines: Equatable, Sendable {
    public let strength: Double
    public static let pitch: CGFloat = 5.0 / 3
    public static let off = GlyphLines(strength: 0)

    public init(strength: Double = 0.70) {
        self.strength = strength.isFinite ? min(1, max(0, strength)) : 0
    }

    /// Give small captions a lighter texture than large display values.
    public func depth(at size: CGFloat) -> Double {
        strength * (0.52 + 0.38 * min(1, max(0, (size - 10) / 7)))
    }
}
