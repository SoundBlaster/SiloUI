import CoreGraphics
import MessagePreviewFeature

/// Shared layout in logical points, independent of either drawing API.
struct PanelGeometry {
    static let viewport = CGSize(width: 360, height: 174)
    static let headerHeight: CGFloat = 32
    static let panelWidth: CGFloat = 298

    let panel: CGRect
    let header: CGRect
    let card: CGRect

    init(frame: PreviewFrame) {
        let height = Self.headerHeight + 82 * frame.panel
        panel = CGRect(
            x: (Self.viewport.width - Self.panelWidth) / 2,
            y: (Self.viewport.height - height) / 2,
            width: Self.panelWidth, height: height
        )
        header = CGRect(origin: panel.origin, size: CGSize(width: panel.width, height: Self.headerHeight))
        let size = CGSize(width: 292 * frame.cardScale, height: 70 * frame.cardScale)
        card = CGRect(
            x: panel.midX - size.width / 2,
            y: header.maxY + 40 - size.height / 2,
            width: size.width, height: size.height
        )
    }
}
