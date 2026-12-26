import SiloCore
import SwiftUI

/// Renders a complete scene. The host owns time and any input handling.
public struct SiloSurface: View {
    public typealias Typography = SiloCore.Typography

    private let scene: SiloCore.Scene
    private let glow: Double
    private let typography: Typography
    private let lines: GlyphLines

    public init(scene: SiloCore.Scene, glow: Double = 0.55, typography: Typography = .terminal,
                lines: GlyphLines = GlyphLines()) {
        self.scene = scene
        self.glow = min(max(glow, 0), 1)
        self.typography = typography
        self.lines = lines
    }

    public var body: some View {
        Canvas { context, size in
            guard let transform = Self.fit(scene.size, in: size) else { return }
            context.concatenate(transform)
            context.clip(to: Path(CGRect(origin: .zero, size: scene.size)))
            paint(scene, in: &context)
            guard glow > 0 else { return }

            // Blur the complete scene once, after occlusion and text layout.
            context.blendMode = .screen
            context.opacity = glow
            context.addFilter(.blur(radius: 3.5))
            context.drawLayer { layer in
                paint(scene, in: &layer)
            }
        }
    }

    static func fit(_ size: CGSize, in bounds: CGSize) -> CGAffineTransform? {
        guard size.width > 0, size.height > 0, bounds.width > 0, bounds.height > 0 else { return nil }
        let scale = min(bounds.width / size.width, bounds.height / size.height)
        return CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: (bounds.width - size.width * scale) / 2,
            ty: (bounds.height - size.height * scale) / 2
        )
    }

    private func paint(_ scene: SiloCore.Scene, in context: inout GraphicsContext) {
        for element in scene.elements {
            var brush = context
            if element.clip != CGRect(origin: .zero, size: scene.size) {
                brush.clip(to: Path(element.clip))
            }
            brush.opacity *= element.intensity
            let color = element.ink.color
            let ink = GraphicsContext.Shading.color(color)
            switch element.primitive {
            case let .fill(rect):
                brush.fill(Path(rect), with: ink)
            case let .outline(rect, width):
                brush.stroke(Path(rect), with: element.ink.stroke, lineWidth: width)
            case let .path(points, width):
                var path = Path()
                path.addLines(points)
                brush.stroke(path, with: element.ink.stroke, lineWidth: width)
            case let .hatch(rect, spacing):
                var pattern = Path()
                for start in stride(from: rect.minX - rect.height, to: rect.maxX, by: max(1, spacing)) {
                    pattern.move(to: CGPoint(x: start, y: rect.maxY))
                    pattern.addLine(to: CGPoint(x: start + rect.height, y: rect.minY))
                }
                brush.clip(to: Path(rect))
                brush.stroke(pattern, with: ink, lineWidth: 0.65)
            case let .image(image, rect):
                brush.draw(Image(decorative: image.pixels, scale: 1), in: rect)
            case let .text(value, rect, size, alignment):
                let typography = element.typography ?? self.typography
                let font: Font = switch typography {
                case .terminal: .system(size: size, weight: .semibold, design: .monospaced)
                case .condensed: .system(size: size, weight: .medium).width(.condensed)
                }
                var text = brush.resolve(Text(verbatim: value).font(font))
                let natural = text.measure(in: CGSize(width: 10000, height: 1000))
                guard natural.width > 0, natural.height > 0, !rect.isEmpty else { continue }
                let scale = min(1, rect.width / natural.width, rect.height / natural.height)
                if lines.strength > 0, element.ink != .background {
                    let low = color.opacity(1 - lines.depth(at: size * scale))
                    let pattern = Gradient(stops: [
                        .init(color: low, location: 0), .init(color: color, location: 0.33),
                        .init(color: color, location: 0.67), .init(color: low, location: 1)
                    ])
                    text.shading = .linearGradient(pattern, startPoint: .zero,
                        endPoint: CGPoint(x: 0, y: GlyphLines.pitch / scale), options: .repeat)
                } else {
                    text.shading = ink
                }
                let offset = (rect.width - natural.width * scale) * alignment.fraction
                brush.translateBy(x: rect.minX + offset, y: rect.midY)
                brush.scaleBy(x: scale, y: scale)
                brush.draw(text, at: .zero, anchor: .leading)
            }
        }
    }
}

private extension Primitive.Alignment {
    var fraction: CGFloat {
        switch self {
        case .leading: 0
        case .center: 0.5
        case .trailing: 1
        }
    }
}

private extension Ink {
    // Static variation inside lit strokes only. No global scan lines or moving beam.
    var stroke: GraphicsContext.Shading {
        guard self != .background else { return .color(color) }
        let dim = color.opacity(0.58)
        return .linearGradient(
            Gradient(colors: [dim, color, color, dim]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: 2.1), options: .repeat
        )
    }

    var color: Color {
        switch self {
        case .background: Color(red: 0.01, green: 0.044, blue: 0.063)
        case .cyan: Color(red: 0.28, green: 0.75, blue: 0.92)
        case .phosphor: Color(red: 0.26, green: 0.87, blue: 0.69)
        case .highlight: Color(red: 0.76, green: 0.94, blue: 1)
        case .amber: Color(red: 1, green: 0.89, blue: 0.59)
        }
    }
}
