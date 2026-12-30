import Foundation
import SiloCore

/// Vertical scroll thumb in local track points. The host owns scrolling and focus.
public struct SiloScrollBar: SiloComponent {
    private let track: CGRect?
    private let content: CGFloat
    private let viewport: CGFloat
    private let offset: CGFloat
    private let minimum: CGFloat
    private let ink: Ink

    public init(in track: CGRect? = nil, content: CGFloat, viewport: CGFloat, offset: CGFloat,
                minimumLength: CGFloat = 18, ink: Ink = .phosphor) {
        self.track = track
        self.content = content
        self.viewport = viewport
        self.offset = offset
        self.minimum = minimumLength
        self.ink = ink
    }

    public var preferredSize: CGSize { track?.extent ?? CGSize(width: 3, height: CGFloat.infinity) }

    public func render(in layout: inout SiloLayout) {
        let rect = track ?? layout.bounds
        guard !rect.isEmpty, rect.width.isFinite, rect.height.isFinite,
              viewport.isFinite, viewport > 0, content.isFinite, content > viewport else { return }
        let length = min(rect.height, max(minimum.isFinite ? minimum : 0, rect.height * (viewport / content)))
        let progress = offset.isFinite ? max(0, min(1, offset / (content - viewport))) : 0
        let y = rect.minY + (rect.height - length) * progress
        layout.draw(.fill(CGRect(x: rect.minX, y: y, width: rect.width, height: length)), ink: ink)
    }
}
