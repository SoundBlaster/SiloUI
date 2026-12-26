import Foundation
import SiloCore

/// Visuals and hit regions share the same local coordinate system.
public struct SiloLayout: Sendable {
    public private(set) var scene: Scene
    public private(set) var targets = [Target]()

    public struct Target: Identifiable, Sendable, Equatable {
        public enum Role: Sendable { case button, textField, scroll }
        public let id: String
        public let label: String
        public let frame: CGRect
        public let role: Role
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
        let visible = frame.intersection(CGRect(origin: .zero, size: scene.size))
        guard !visible.isEmpty else { return }
        targets.append(Target(id: id, label: label, frame: visible, role: role))
    }

    mutating func append(_ child: SiloLayout, at point: CGPoint, clippedTo rect: CGRect, preservingTraces: Bool = true) {
        scene.append(child.scene, at: point, clippedTo: rect, preservingTraces: preservingTraces)
        for target in child.targets {
            let bounds = target.frame.offsetBy(dx: point.x, dy: point.y).intersection(rect)
            register(target.id, label: target.label, in: bounds, role: target.role)
        }
    }
}

public protocol SiloComponent: Sendable {
    func render(in layout: inout SiloLayout)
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

public struct SiloPanel: SiloComponent {
    let frame: CGRect
    let border: Ink?
    let content: [any SiloComponent]

    public init(_ frame: CGRect, border: Ink? = .phosphor, @SiloBuilder content: () -> [any SiloComponent]) {
        self.frame = frame
        self.border = border
        self.content = content()
    }

    public func render(in layout: inout SiloLayout) {
        let child = SiloLayout(size: frame.size, content: { content })
        layout.append(child, at: frame.origin, clippedTo: frame)
        if let border { layout.draw(.outline(frame, width: 0.8), ink: border, intensity: 0.65) }
    }
}

public struct SiloScrollView: SiloComponent {
    let frame: CGRect
    let contentHeight: CGFloat
    let offset: CGFloat
    let id: String
    let title: String
    let content: [any SiloComponent]

    public init(_ title: String, id: String, in frame: CGRect, height: CGFloat, offset: CGFloat,
                @SiloBuilder content: () -> [any SiloComponent]) {
        self.frame = frame
        self.contentHeight = max(height, frame.height)
        self.offset = min(max(0, offset), max(0, height - frame.height))
        self.id = id
        self.title = title
        self.content = content()
    }

    public func render(in layout: inout SiloLayout) {
        let child = SiloLayout(size: CGSize(width: frame.width, height: contentHeight), content: { content })
        // A moving viewport must never leave trails, even with outlined controls inside.
        layout.append(child, at: CGPoint(x: frame.minX, y: frame.minY - offset), clippedTo: frame,
                      preservingTraces: false)
        guard contentHeight > frame.height else { return }
        layout.register(id, label: title, in: frame, role: .scroll)
        let track = CGRect(x: frame.maxX - 6, y: frame.minY, width: 5, height: frame.height)
        let scale = frame.height / contentHeight
        layout.draw(.hatch(track, spacing: 4), ink: .phosphor, intensity: 0.58)
        layout.draw(.fill(CGRect(x: track.minX + 1, y: track.minY + offset * scale,
                                 width: 3, height: frame.height * scale)), ink: .phosphor)
    }
}
