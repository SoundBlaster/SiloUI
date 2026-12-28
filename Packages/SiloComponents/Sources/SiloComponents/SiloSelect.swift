import Foundation
import SiloCore

/// Geometry shared by the terminal frame and the host's scrollable options.
public struct SiloSelectLayout: Sendable {
    public static let header: CGFloat = 40
    public static let footer: CGFloat = 30
    public static let row: CGFloat = 32
    public let frame: CGRect
    public let pageSize: Int

    public init(anchor: CGRect, viewport: CGRect, count: Int) {
        let below = viewport.maxY - anchor.maxY
        let above = anchor.minY - viewport.minY
        let chrome = Self.header + Self.footer
        let rows = min(9, max(1, count))
        let desired = chrome + CGFloat(rows) * Self.row
        let opensUp = below < desired && above > below
        let space = max(0, opensUp ? above : below)
        pageSize = min(rows, max(1, Int((space - chrome) / Self.row)))
        let height = min(viewport.height, chrome + CGFloat(pageSize) * Self.row)
        let width = min(viewport.width, max(320, min(560, anchor.width)))
        let x = min(max(viewport.minX, anchor.minX), viewport.maxX - width)
        let y = opensUp ? anchor.minY - height : anchor.maxY
        frame = CGRect(x: x, y: min(max(viewport.minY, y), viewport.maxY - height),
                       width: width, height: height)
    }
}

/// Static chrome for a select popup. The host supplies editable and accessible content.
public struct SiloSelect: SiloComponent {
    let counter: String
    let hint: String

    public init(counter: String, hint: String) {
        self.counter = counter
        self.hint = hint
    }

    public func render(in layout: inout SiloLayout) {
        let bounds = layout.bounds
        let footer = bounds.height - SiloSelectLayout.footer
        layout.draw(.outline(bounds.insetBy(dx: 1, dy: 1), width: 1.5), ink: .phosphor)
        for y in [SiloSelectLayout.header, footer] {
            layout.draw(.fill(CGRect(x: 1, y: y, width: bounds.width - 2, height: 1)),
                        ink: .phosphor, intensity: 0.55)
        }
        let line = CGRect(x: 12, y: footer, width: bounds.width - 24, height: SiloSelectLayout.footer)
        SiloText(counter, in: line, size: 12, ink: .phosphor, font: .terminal).render(in: &layout)
        SiloText(hint, in: line, size: 11, ink: .highlight, alignment: .trailing,
                 font: .terminal).render(in: &layout)
    }
}
