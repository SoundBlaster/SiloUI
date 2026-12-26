import Foundation
import SiloCore

/// Arranges children from top to bottom. Alignment positions narrower children.
public struct SiloVStack: SiloComponent {
    private let stack: Stack

    public init(alignment: Primitive.Alignment = .leading, spacing: CGFloat = 0,
                @SiloBuilder content: () -> [any SiloComponent]) {
        let anchor: CGFloat = switch alignment {
        case .leading: 0
        case .center: 0.5
        case .trailing: 1
        }
        stack = Stack(vertical: true, anchor: anchor, spacing: spacing, children: content())
    }

    public var preferredSize: CGSize { stack.size }
    public func render(in layout: inout SiloLayout) { stack.render(in: &layout) }
}

/// Arranges children from left to right. Alignment positions shorter children.
public struct SiloHStack: SiloComponent {
    public enum Alignment: Sendable { case top, center, bottom }
    private let stack: Stack

    public init(alignment: Alignment = .center, spacing: CGFloat = 0,
                @SiloBuilder content: () -> [any SiloComponent]) {
        let anchor: CGFloat = switch alignment {
        case .top: 0
        case .center: 0.5
        case .bottom: 1
        }
        stack = Stack(vertical: false, anchor: anchor, spacing: spacing, children: content())
    }

    public var preferredSize: CGSize { stack.size }
    public func render(in layout: inout SiloLayout) { stack.render(in: &layout) }
}

/// Reserves a flexible share of the enclosing stack's main axis without drawing.
public struct SiloSpacer: SiloComponent {
    public init() {}
    // The stack supplies the flexible axis. A fixed-width spacer must not stretch a row vertically.
    public var preferredSize: CGSize { .zero }
    public func render(in layout: inout SiloLayout) {}
}

public extension SiloComponent {
    /// Requests a size on either axis. Omit an axis to inherit it, or pass infinity to share space.
    func frame(width: CGFloat? = nil, height: CGFloat? = nil) -> some SiloComponent {
        Frame(child: self, width: width?.length, height: height?.length)
    }

    /// Insets the drawing and hit regions on all four sides.
    func padding(_ amount: CGFloat) -> some SiloComponent {
        padding(horizontal: amount, vertical: amount)
    }

    /// Insets each pair of opposite sides by the specified amount.
    func padding(horizontal: CGFloat = 0, vertical: CGFloat = 0) -> some SiloComponent {
        Padding(child: self, x: horizontal.distance, y: vertical.distance)
    }
}

private struct Frame: SiloComponent {
    let child: any SiloComponent
    let width: CGFloat?
    let height: CGFloat?

    var preferredSize: CGSize {
        let size = child.preferredSize
        return CGSize(width: width ?? size.width, height: height ?? size.height)
    }

    func render(in layout: inout SiloLayout) {
        let bounds = layout.bounds
        let w = min(width ?? bounds.width, bounds.width)
        let h = min(height ?? bounds.height, bounds.height)
        if w == bounds.width, h == bounds.height {
            child.render(in: &layout)
        } else {
            layout.place(child, in: CGRect(x: (bounds.width - w) / 2, y: (bounds.height - h) / 2, width: w, height: h))
        }
    }
}

private struct Padding: SiloComponent {
    let child: any SiloComponent
    let x: CGFloat
    let y: CGFloat

    var preferredSize: CGSize {
        let size = child.preferredSize
        return CGSize(width: size.width + 2 * x, height: size.height + 2 * y)
    }

    func render(in layout: inout SiloLayout) {
        guard layout.bounds.width > 2 * x, layout.bounds.height > 2 * y else { return }
        layout.place(child, in: layout.bounds.insetBy(dx: x, dy: y))
    }
}

private struct Stack: Sendable {
    let vertical: Bool
    let anchor: CGFloat
    let spacing: CGFloat
    let items: [(child: any SiloComponent, length: CGFloat, breadth: CGFloat)]
    let fixed: CGFloat
    let flexible: Int
    let size: CGSize

    init(vertical: Bool, anchor: CGFloat, spacing: CGFloat, children: [any SiloComponent]) {
        self.vertical = vertical
        self.anchor = anchor
        self.spacing = spacing.distance
        // Measure once in local axes. Placement never rebuilds a child or calls its builder.
        items = children.map { child in
            if child is SiloSpacer { return (child, .infinity, 0) }
            let size = child.preferredSize
            let main = vertical ? size.height : size.width
            let cross = vertical ? size.width : size.height
            return (child, main.length, cross.length)
        }
        fixed = items.reduce(0) { $0 + ($1.length.isFinite ? $1.length : 0) }
        flexible = items.count { $0.length.isInfinite }
        let length = flexible > 0 ? CGFloat.infinity : fixed + self.spacing * CGFloat(max(0, items.count - 1))
        let breadth = items.reduce(CGFloat.zero) { max($0, $1.breadth) }
        size = vertical ? CGSize(width: breadth, height: length) : CGSize(width: length, height: breadth)
    }

    func render(in layout: inout SiloLayout) {
        let bounds = layout.bounds
        let length = vertical ? bounds.height : bounds.width
        let breadth = vertical ? bounds.width : bounds.height
        guard !items.isEmpty, length > 0, breadth > 0 else { return }
        // Give up spacing first, then compress fixed requests proportionally if needed.
        let gaps = CGFloat(items.count - 1)
        let gap = gaps > 0 ? min(spacing, max(0, length - fixed) / gaps) : 0
        let scale = fixed > length ? length / fixed : 1
        let share = flexible > 0 ? max(0, length - fixed - gap * gaps) / CGFloat(flexible) : 0
        var cursor: CGFloat = 0
        for item in items {
            let main = item.length.isFinite ? item.length * scale : share
            let cross = min(breadth, item.breadth)
            let offset = (breadth - cross) * anchor
            let rect = vertical
                ? CGRect(x: offset, y: cursor, width: cross, height: main)
                : CGRect(x: cursor, y: offset, width: main, height: cross)
            if main > 0, cross > 0 { layout.place(item.child, in: rect) }
            cursor += main + gap
        }
    }
}

extension CGRect {
    var extent: CGSize { CGSize(width: max(0, maxX), height: max(0, maxY)) }
}

extension Array where Element == any SiloComponent {
    var overlaySize: CGSize {
        reduce(.zero) { result, item in
            let size = item.preferredSize
            return CGSize(width: Swift.max(result.width, size.width), height: Swift.max(result.height, size.height))
        }
    }
}

private extension CGFloat {
    var length: CGFloat { self > 0 ? self : 0 }
    var distance: CGFloat { isFinite ? length : 0 }
}
