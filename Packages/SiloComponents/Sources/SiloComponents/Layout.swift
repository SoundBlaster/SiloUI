import Foundation
import SiloCore

/// Visuals and hit regions share the same local coordinate system.
public struct SiloLayout: Sendable {
    public private(set) var scene: Scene
    public private(set) var targets = [Target]()
    /// The rectangle assigned to the current component in its own coordinates.
    public var bounds: CGRect { CGRect(origin: .zero, size: scene.size) }

    public struct Target: Identifiable, Sendable, Equatable {
        public enum Role: Sendable { case button, textField, scroll }
        public let id: String
        public let label: String
        public let frame: CGRect
        public let role: Role
        /// The nearest scrolling viewport containing the target, if any.
        public let scrollContainerID: String?
    }

    public init(size: CGSize, @SiloBuilder content: () -> [any SiloComponent]) {
        scene = Scene(size: size)
        for item in content() { item.render(in: &self) }
    }

    public mutating func add(_ child: Scene, at origin: CGPoint) {
        scene.append(child, at: origin)
    }

    public mutating func draw(_ primitive: Primitive, ink: Ink, intensity: Double = 1,
                              typography: Typography? = nil, traceID: String? = nil) {
        scene.draw(primitive, ink: ink, intensity: intensity, typography: typography, traceID: traceID)
    }

    public mutating func register(_ id: String, label: String, in frame: CGRect, role: Target.Role) {
        register(id, label: label, in: frame, role: role, scrollContainerID: nil)
    }

    private mutating func register(_ id: String, label: String, in frame: CGRect, role: Target.Role,
                                   scrollContainerID: String?) {
        let visible = frame.intersection(bounds)
        guard !visible.isEmpty else { return }
        targets.append(Target(id: id, label: label, frame: visible, role: role, scrollContainerID: scrollContainerID))
    }

    /// Renders a child in local coordinates and clips its drawing and targets together.
    public mutating func place(_ child: any SiloComponent, in frame: CGRect) {
        guard frame.width.isFinite, frame.height.isFinite, !frame.isEmpty, frame.intersects(bounds) else { return }
        let result = SiloLayout(size: frame.size) { child }
        append(result, at: frame.origin, clippedTo: frame)
    }

    mutating func append(_ child: SiloLayout, at point: CGPoint, clippedTo rect: CGRect,
                         preservingTraces: Bool = true, scrollContainerID: String? = nil) {
        scene.append(child.scene, at: point, clippedTo: rect, preservingTraces: preservingTraces)
        for target in child.targets {
            let bounds = target.frame.offsetBy(dx: point.x, dy: point.y).intersection(rect)
            register(target.id, label: target.label, in: bounds, role: target.role,
                     scrollContainerID: target.scrollContainerID ?? scrollContainerID)
        }
    }
}

public protocol SiloComponent: Sendable {
    /// A finite length requests points. Infinity shares the remaining space along that axis.
    var preferredSize: CGSize { get }
    func render(in layout: inout SiloLayout)
}

public extension SiloComponent {
    /// By default a custom drawing can use the entire proposed rectangle.
    var preferredSize: CGSize { .flexible }
}

private extension CGSize {
    static let flexible = CGSize(width: CGFloat.infinity, height: CGFloat.infinity)
}

@resultBuilder
public enum SiloBuilder {
    public typealias Content = [any SiloComponent]
    public static func buildExpression(_ item: any SiloComponent) -> Content { [item] }
    public static func buildExpression(_ items: Content) -> Content { items }
    public static func buildBlock(_ parts: Content...) -> Content { parts.flatMap { $0 } }
    public static func buildEither(first: Content) -> Content { first }
    public static func buildEither(second: Content) -> Content { second }
    public static func buildOptional(_ part: Content?) -> Content { part ?? [] }
    public static func buildArray(_ parts: [Content]) -> Content { parts.flatMap { $0 } }
}

/// Overlays children in a shared local rectangle and draws an optional border last.
public struct SiloPanel: SiloComponent {
    let frame: CGRect?
    let border: Ink?
    let content: [any SiloComponent]

    public init(_ frame: CGRect? = nil, border: Ink? = .phosphor, @SiloBuilder content: () -> [any SiloComponent]) {
        self.frame = frame
        self.border = border
        self.content = content()
    }

    public var preferredSize: CGSize { frame?.extent ?? (content.isEmpty ? .flexible : content.overlaySize) }

    public func render(in layout: inout SiloLayout) {
        if let frame {
            let child = SiloLayout(size: frame.size, content: { content })
            layout.append(child, at: frame.origin, clippedTo: frame)
        } else {
            for item in content { item.render(in: &layout) }
        }
        if let border {
            let rect = frame ?? layout.bounds.insetBy(dx: 0.4, dy: 0.4)
            layout.draw(.outline(rect, width: 0.8), ink: border, intensity: 0.65)
        }
    }
}

/// A vertically clipped viewport. The host owns the offset and handles scroll gestures.
public struct SiloScrollView: SiloComponent {
    let frame: CGRect?
    let contentHeight: CGFloat?
    let offset: CGFloat
    let id: String
    let title: String
    let content: [any SiloComponent]

    /// Omit height for a finite stack. Supply the full height when rendering just the visible rows.
    public init(_ title: String, id: String, in frame: CGRect? = nil, height: CGFloat? = nil, offset: CGFloat = 0,
                @SiloBuilder content: () -> [any SiloComponent]) {
        self.frame = frame
        self.contentHeight = height
        self.offset = offset
        self.id = id
        self.title = title
        self.content = content()
    }

    public var preferredSize: CGSize { frame?.extent ?? .flexible }

    public func render(in layout: inout SiloLayout) {
        let frame = frame ?? layout.bounds
        guard !frame.isEmpty else { return }
        let height = contentHeight ?? content.overlaySize.height
        let contentHeight = height.isFinite ? max(height, frame.height) : frame.height
        let offset = offset.isFinite ? min(max(0, offset), contentHeight - frame.height) : 0
        let child = SiloLayout(size: CGSize(width: frame.width, height: contentHeight), content: { content })
        // A moving viewport must never leave trails, even with outlined controls inside.
        layout.append(child, at: CGPoint(x: frame.minX, y: frame.minY - offset), clippedTo: frame,
                      preservingTraces: false, scrollContainerID: contentHeight > frame.height ? id : nil)
        guard contentHeight > frame.height else { return }
        layout.register(id, label: title, in: frame, role: .scroll)
        let track = CGRect(x: frame.maxX - 6, y: frame.minY, width: 5, height: frame.height)
        let scale = frame.height / contentHeight
        layout.draw(.hatch(track, spacing: 4), ink: .phosphor, intensity: 0.58)
        layout.draw(.fill(CGRect(x: track.minX + 1, y: track.minY + offset * scale,
                                 width: 3, height: frame.height * scale)), ink: .phosphor)
    }
}
