import Foundation
import SiloCore

/// Static outline for indeterminate work. The host schedules visibility and may
/// animate the frame with the same trace ID, independently of layout.
public struct SiloActivityIndicator: SiloComponent {
    public static let traceID = "activity"
    private let frame: CGRect?
    private let ink: Ink

    public init(in frame: CGRect? = nil, ink: Ink = .phosphor) {
        self.frame = frame
        self.ink = ink
    }

    public var preferredSize: CGSize { frame?.extent ?? CGSize(width: 16, height: 16) }

    public func render(in layout: inout SiloLayout) {
        let box = frame ?? layout.bounds
        guard !box.isEmpty else { return }
        layout.draw(.outline(box, width: 1), ink: ink, traceID: Self.traceID)
    }
}

/// A single status line with a leading caption and an optional trailing command.
/// Reserve space for a gauge or hints with trailingWidth, then overlay that content
/// in the same local coordinates. The host supplies measured column widths.
public struct SiloStatusBar: SiloComponent {
    private let caption: String
    private let message: String
    private let captionWidth: CGFloat
    private let trailingWidth: CGFloat
    private let size: CGFloat
    private let ink: Ink
    private let activity: Bool
    private let activityInk: Ink
    private let action: SiloButton?

    public init(_ caption: String, message: String, captionWidth: CGFloat, trailingWidth: CGFloat = 0,
                size: CGFloat = 12, ink: Ink = .cyan, activity: Bool = false,
                activityInk: Ink = .phosphor, action: SiloButton? = nil) {
        self.caption = caption
        self.message = message
        self.captionWidth = max(0, captionWidth)
        self.trailingWidth = max(0, trailingWidth)
        self.size = size
        self.ink = ink
        self.activity = activity
        self.activityInk = activityInk
        self.action = action
    }

    public var preferredSize: CGSize { CGSize(width: CGFloat.infinity, height: 30) }

    public func render(in layout: inout SiloLayout) {
        let bounds = layout.bounds
        let width = min(bounds.width, captionWidth)
        SiloText(caption, in: CGRect(x: 0, y: 0, width: width, height: bounds.height),
                 size: size, ink: .phosphor).render(in: &layout)
        var x = width
        if activity, bounds.width - trailingWidth - x >= 24, bounds.height >= 16 {
            SiloActivityIndicator(in: CGRect(x: x, y: bounds.midY - 8, width: 16, height: 16),
                                  ink: activityInk).render(in: &layout)
            x += 24
        }
        let available = bounds.width - trailingWidth - x
        if available > 0 {
            SiloText(message, in: CGRect(x: x, y: 0, width: available, height: bounds.height),
                     size: size, ink: ink).render(in: &layout)
        }
        action?.render(in: &layout)
    }
}
