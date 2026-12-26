import CoreGraphics
import MessagePreviewFeature
import SiloCore

/// The adapter is the only place that maps a mail preview onto display primitives.
enum MessageScene {
    static func make(_ frame: PreviewFrame) -> Scene {
        let layout = PanelGeometry(frame: frame)
        var scene = Scene(size: PanelGeometry.viewport)
        let screen = CGRect(origin: .zero, size: scene.size)
        scene.draw(.fill(screen), ink: .background)
        scene.draw(.hatch(screen, spacing: 4), ink: .cyan, intensity: 0.22)
        drawRegistrationMarks(in: &scene)
        scene.draw(.fill(layout.panel.insetBy(dx: -3, dy: -3)), ink: .background)
        scene.draw(.fill(layout.header), ink: .cyan, intensity: 0.85)

        let header = layout.header
        let icon = CGRect(x: header.minX + 11, y: header.midY - 5, width: 15, height: 10)
        scene.draw(.outline(icon, width: 1.4), ink: .background)
        scene.draw(.path([
            CGPoint(x: icon.minX, y: icon.minY),
            CGPoint(x: icon.midX, y: icon.midY + 1),
            CGPoint(x: icon.maxX, y: icon.minY)
        ], width: 1.3), ink: .background)
        scene.draw(.text("1 NEW MESSAGE", in: header.insetBy(dx: 34, dy: 2),
                         size: 12.5, alignment: .leading), ink: .background)
        scene.draw(.text(frame.message.time, in: header.insetBy(dx: 32, dy: 2),
                         size: 12.5, alignment: .trailing), ink: .background)
        let x = header.maxX - 16
        let y = header.midY
        let offset = 2 - 4 * frame.panel
        scene.draw(.path([CGPoint(x: x - 5, y: y - offset), CGPoint(x: x, y: y + offset),
                          CGPoint(x: x + 5, y: y - offset)], width: 1.5), ink: .background)
        if frame.panel > 0 {
            let footer = CGRect(x: layout.panel.minX, y: layout.panel.maxY - 3,
                                width: layout.panel.width, height: 3)
            scene.draw(.fill(footer), ink: .cyan, intensity: 0.8 * frame.panel)
        }
        if frame.card > 0 {
            drawCard(frame, in: layout.card, on: &scene)
        }
        return scene
    }

    private static func drawCard(_ frame: PreviewFrame, in rect: CGRect, on scene: inout Scene) {
        let s = frame.cardScale
        scene.draw(.outline(rect, width: 1.6 * s), ink: .cyan, intensity: frame.card)
        let textWidth = rect.width - 26 * s
        let sender = CGRect(x: rect.minX + 13 * s, y: rect.minY + 10 * s,
                            width: textWidth, height: 18 * s)
        let subject = CGRect(x: sender.minX, y: rect.minY + 30 * s, width: textWidth, height: 28 * s)
        scene.draw(.text("FROM  /  " + frame.message.sender.uppercased(), in: sender,
                         size: 11.5 * s, alignment: .leading), ink: .phosphor, intensity: frame.card)
        scene.draw(.text(frame.message.subject.uppercased(), in: subject,
                         size: 17.5 * s, alignment: .leading), ink: .amber, intensity: frame.card)
    }

    private static func drawRegistrationMarks(in scene: inout Scene) {
        let size = scene.size
        for x in [CGFloat(10), size.width - 10] {
            for y in [CGFloat(10), size.height - 10] {
                let dx: CGFloat = x == 10 ? 10 : -10
                let dy: CGFloat = y == 10 ? 7 : -7
                scene.draw(.path([CGPoint(x: x + dx, y: y), CGPoint(x: x, y: y),
                                  CGPoint(x: x, y: y + dy)], width: 1),
                           ink: .phosphor, intensity: 0.74, traceID: "corner.\(Int(x)).\(Int(y))")
            }
        }
    }
}
