import Foundation
import SiloCore

public struct SiloShape: SiloComponent {
    let primitive: @Sendable (CGRect) -> Primitive
    let ink: Ink
    let intensity: Double
    let traceID: String?

    public init(_ primitive: Primitive, ink: Ink = .phosphor, intensity: Double = 1, traceID: String? = nil) {
        self.init(ink: ink, intensity: intensity, traceID: traceID) { _ in primitive }
    }

    /// Builds a primitive using the local rectangle assigned during placement.
    public init(ink: Ink = .phosphor, intensity: Double = 1, traceID: String? = nil,
                _ primitive: @escaping @Sendable (CGRect) -> Primitive) {
        self.primitive = primitive
        self.ink = ink
        self.intensity = intensity
        self.traceID = traceID
    }

    public func render(in layout: inout SiloLayout) {
        layout.draw(primitive(layout.bounds), ink: ink, intensity: intensity, traceID: traceID)
    }
}

/// A single line of text. The stack supplies its width independently of the renderer and font atlas.
public struct SiloText: SiloComponent {
    let value: String
    let frame: CGRect?
    let size: CGFloat
    let ink: Ink
    let intensity: Double
    let alignment: Primitive.Alignment
    let font: Typography

    public init(_ value: String, in frame: CGRect? = nil, size: CGFloat = 14, ink: Ink = .highlight,
                intensity: Double = 1, alignment: Primitive.Alignment = .leading, font: Typography = .condensed) {
        self.value = value
        self.frame = frame
        self.size = size
        self.ink = ink
        self.intensity = intensity
        self.alignment = alignment
        self.font = font
    }

    public var preferredSize: CGSize { frame?.extent ?? CGSize(width: CGFloat.infinity, height: ceil(1.3 * size)) }

    public func render(in layout: inout SiloLayout) {
        layout.draw(.text(value, in: frame ?? layout.bounds, size: size, alignment: alignment),
                    ink: ink, intensity: intensity, typography: font)
    }
}

/// A labeled hit region with a preferred height of 44 points.
public struct SiloButton: SiloComponent {
    public enum Style: Sendable { case outline, filled, plain }
    let title: String
    let id: String
    let label: String
    let frame: CGRect?
    let style: Style
    let ink: Ink
    let size: CGFloat
    let isEnabled: Bool
    let alignment: Primitive.Alignment
    let titleInset: CGFloat

    public init(_ title: String, id: String, in frame: CGRect? = nil, label: String? = nil,
                style: Style = .outline, ink: Ink = .phosphor, size: CGFloat = 15,
                isEnabled: Bool = true, alignment: Primitive.Alignment = .center, titleInset: CGFloat = 6) {
        self.title = title
        self.id = id
        self.frame = frame
        self.label = label ?? title
        self.style = style
        self.ink = ink
        self.size = size
        self.isEnabled = isEnabled
        self.alignment = alignment
        self.titleInset = max(0, titleInset)
    }

    public var preferredSize: CGSize { frame?.extent ?? CGSize(width: CGFloat.infinity, height: 44) }

    public func render(in layout: inout SiloLayout) {
        let frame = frame ?? layout.bounds
        let opacity = isEnabled ? 1.0 : 0.35
        switch style {
        case .outline:
            let border = self.frame ?? frame.insetBy(dx: 0.45, dy: 0.45)
            layout.draw(.outline(border, width: 0.9), ink: ink, intensity: 0.75 * opacity, traceID: "button." + id)
        case .filled: layout.draw(.fill(frame), ink: ink, intensity: 0.92 * opacity)
        case .plain: break
        }
        if !title.isEmpty, frame.width > 2 * titleInset, frame.height > 4 {
            SiloText(title, in: frame.insetBy(dx: titleInset, dy: 2), size: size, ink: style == .filled ? .background : ink,
                     intensity: opacity, alignment: alignment).render(in: &layout)
        }
        if isEnabled { layout.register(id, label: label, in: frame, role: .button) }
    }
}

/// A 44-point text field. The host supplies the current value and manages focus.
public struct SiloTextField: SiloComponent {
    let title: String
    let value: String
    let id: String
    let frame: CGRect?
    let focused: Bool

    public init(_ title: String, id: String, value: String, in frame: CGRect? = nil, focused: Bool = false) {
        self.title = title
        self.value = value
        self.id = id
        self.frame = frame
        self.focused = focused
    }

    public var preferredSize: CGSize { frame?.extent ?? CGSize(width: CGFloat.infinity, height: 44) }

    public func render(in layout: inout SiloLayout) {
        let frame = frame ?? layout.bounds
        let border = self.frame ?? frame.insetBy(dx: 0.5, dy: 0.5)
        layout.draw(.fill(frame), ink: .cyan, intensity: 0.055)
        layout.draw(.outline(border, width: 1), ink: focused ? .amber : .cyan, intensity: 0.9,
                    traceID: "field." + id)
        layout.register(id, label: title, in: frame, role: .textField)
        guard frame.width > 24, frame.height > 10 else { return }
        let visible = value.isEmpty && !focused ? title : value
        let caret = focused ? "▏" : ""
        SiloText(visible + caret, in: frame.insetBy(dx: 12, dy: 5), size: 16,
                 ink: value.isEmpty && !focused ? .cyan : .highlight,
                 intensity: value.isEmpty && !focused ? 0.8 : 1).render(in: &layout)
    }
}

/// A horizontal gauge with a preferred height of 6 points.
public struct SiloProgressBar: SiloComponent {
    let value: Double
    let frame: CGRect?
    let ink: Ink

    public init(_ value: Double, in frame: CGRect? = nil, ink: Ink = .phosphor) {
        self.value = value.isFinite ? min(1, max(0, value)) : 0
        self.frame = frame
        self.ink = ink
    }

    public var preferredSize: CGSize { frame?.extent ?? CGSize(width: CGFloat.infinity, height: 6) }

    public func render(in layout: inout SiloLayout) {
        let frame = frame ?? layout.bounds
        layout.draw(.hatch(frame, spacing: 4), ink: ink, intensity: 0.45)
        if value > 0 {
            layout.draw(.fill(CGRect(origin: frame.origin,
                                     size: CGSize(width: frame.width * value, height: frame.height))), ink: ink)
        }
    }
}
