import Foundation
import SiloCore

public struct SiloShape: SiloComponent {
    let primitive: Primitive
    let ink: Ink
    let intensity: Double
    let traceID: String?

    public init(_ primitive: Primitive, ink: Ink = .phosphor, intensity: Double = 1, traceID: String? = nil) {
        self.primitive = primitive
        self.ink = ink
        self.intensity = intensity
        self.traceID = traceID
    }

    public func render(in layout: inout SiloLayout) {
        layout.draw(primitive, ink: ink, intensity: intensity, traceID: traceID)
    }
}

public struct SiloText: SiloComponent {
    let value: String
    let frame: CGRect
    let size: CGFloat
    let ink: Ink
    let intensity: Double
    let alignment: Primitive.Alignment
    let font: Typography

    public init(_ value: String, in frame: CGRect, size: CGFloat = 14, ink: Ink = .highlight,
                intensity: Double = 1, alignment: Primitive.Alignment = .leading, font: Typography = .condensed) {
        self.value = value
        self.frame = frame
        self.size = size
        self.ink = ink
        self.intensity = intensity
        self.alignment = alignment
        self.font = font
    }

    public func render(in layout: inout SiloLayout) {
        layout.draw(.text(value, in: frame, size: size, alignment: alignment),
                    ink: ink, intensity: intensity, typography: font)
    }
}

public struct SiloButton: SiloComponent {
    public enum Style: Sendable { case outline, filled, plain }
    let title: String
    let id: String
    let label: String
    let frame: CGRect
    let style: Style
    let ink: Ink
    let size: CGFloat

    public init(_ title: String, id: String, in frame: CGRect, label: String? = nil,
                style: Style = .outline, ink: Ink = .phosphor, size: CGFloat = 15) {
        self.title = title
        self.id = id
        self.frame = frame
        self.label = label ?? title
        self.style = style
        self.ink = ink
        self.size = size
    }

    public func render(in layout: inout SiloLayout) {
        switch style {
        case .outline:
            layout.draw(.outline(frame, width: 0.9), ink: ink, intensity: 0.75, traceID: "button." + id)
        case .filled: layout.draw(.fill(frame), ink: ink, intensity: 0.92)
        case .plain: break
        }
        if !title.isEmpty {
            SiloText(title, in: frame.insetBy(dx: 6, dy: 2), size: size, ink: style == .filled ? .background : ink,
                     alignment: .center).render(in: &layout)
        }
        layout.register(id, label: label, in: frame, role: .button)
    }
}

public struct SiloTextField: SiloComponent {
    let title: String
    let value: String
    let id: String
    let frame: CGRect
    let focused: Bool

    public init(_ title: String, id: String, value: String, in frame: CGRect, focused: Bool) {
        self.title = title
        self.value = value
        self.id = id
        self.frame = frame
        self.focused = focused
    }

    public func render(in layout: inout SiloLayout) {
        layout.draw(.fill(frame), ink: .cyan, intensity: 0.055)
        layout.draw(.outline(frame, width: 1), ink: focused ? .amber : .cyan, intensity: 0.9,
                    traceID: "field." + id)
        let visible = value.isEmpty && !focused ? title : value
        let caret = focused ? "▏" : ""
        SiloText(visible + caret, in: frame.insetBy(dx: 12, dy: 5), size: 16,
                 ink: value.isEmpty && !focused ? .cyan : .highlight,
                 intensity: value.isEmpty && !focused ? 0.8 : 1).render(in: &layout)
        layout.register(id, label: title, in: frame, role: .textField)
    }
}

public struct SiloProgressBar: SiloComponent {
    let value: Double
    let frame: CGRect
    let ink: Ink

    public init(_ value: Double, in frame: CGRect, ink: Ink = .phosphor) {
        self.value = value.isFinite ? min(1, max(0, value)) : 0
        self.frame = frame
        self.ink = ink
    }

    public func render(in layout: inout SiloLayout) {
        layout.draw(.hatch(frame, spacing: 4), ink: ink, intensity: 0.45)
        if value > 0 {
            layout.draw(.fill(CGRect(origin: frame.origin,
                                     size: CGSize(width: frame.width * value, height: frame.height))), ink: ink)
        }
    }
}
