import CoreGraphics
import Foundation

/// A flat display list. All frames and clips are in the root's logical coordinates.
public struct Scene: Equatable, Sendable {
    public let size: CGSize
    public private(set) var elements: [Element] = []

    public init(size: CGSize) {
        self.size = size
    }

    public mutating func draw(_ primitive: Primitive, ink: Ink, intensity: Double = 1,
                              typography: Typography? = nil, clip: CGRect? = nil, traceID: String? = nil) {
        let bounds = CGRect(origin: .zero, size: size)
        let visible = clip.map { bounds.intersection($0) } ?? bounds
        guard !visible.isEmpty, intensity.isFinite, intensity > 0 else { return }
        elements.append(Element(primitive: primitive, ink: ink, intensity: min(1, intensity),
                                typography: typography, clip: visible, traceID: traceID))
    }

    /// Compose a local scene, preserving its own viewport and any nested clipping.
    public mutating func append(_ child: Scene, at origin: CGPoint, clippedTo viewport: CGRect? = nil,
                                preservingTraces: Bool = true) {
        for element in child.elements {
            let clip = element.clip.offsetBy(dx: origin.x, dy: origin.y)
            draw(element.primitive.offset(by: origin), ink: element.ink, intensity: element.intensity,
                 typography: element.typography, clip: viewport.map { clip.intersection($0) } ?? clip,
                 traceID: preservingTraces ? element.traceID : nil)
        }
    }

    public struct Element: Equatable, Sendable {
        public let primitive: Primitive
        public let ink: Ink
        public let intensity: Double
        public let typography: Typography?
        public let clip: CGRect
        /// Stable identity for an explicitly animated contour. Ordinary content has no history.
        public let traceID: String?
    }
}

public enum Typography: Equatable, Sendable { case terminal, condensed }
public enum Ink: Sendable { case background, phosphor, cyan, highlight, amber }

/// Construct once per immutable raster. Copies share a texture key, including across scroll updates.
public struct SceneImage: Equatable, Sendable {
    public let id = UUID()
    public let pixels: CGImage

    public init(_ pixels: CGImage) { self.pixels = pixels }
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

public enum Primitive: Equatable, Sendable {
    public enum Alignment: Sendable { case leading, center, trailing }

    case fill(CGRect)
    case outline(CGRect, width: CGFloat)
    case path([CGPoint], width: CGFloat)
    case hatch(CGRect, spacing: CGFloat)
    case text(String, in: CGRect, size: CGFloat, alignment: Alignment)
    case image(SceneImage, in: CGRect)

    fileprivate func offset(by p: CGPoint) -> Self {
        func moved(_ rect: CGRect) -> CGRect { rect.offsetBy(dx: p.x, dy: p.y) }
        switch self {
        case let .fill(r): return .fill(moved(r))
        case let .outline(r, w): return .outline(moved(r), width: w)
        case let .hatch(r, spacing): return .hatch(moved(r), spacing: spacing)
        case let .path(points, w):
            return .path(points.map { CGPoint(x: $0.x + p.x, y: $0.y + p.y) }, width: w)
        case let .text(value, r, size, alignment):
            return .text(value, in: moved(r), size: size, alignment: alignment)
        case let .image(image, r): return .image(image, in: moved(r))
        }
    }
}
