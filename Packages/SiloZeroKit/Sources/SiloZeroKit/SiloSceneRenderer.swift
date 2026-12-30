import CoreText
import SiloCore
import ZeroKitCore
#if os(macOS)
import AppKit
import ZeroKitMac
private typealias PlatformFont = NSFont
#else
import UIKit
import ZeroKitIOS
private typealias PlatformFont = UIFont
#endif

/// Maps local SiloUI coordinates into the host canvas, in points.
/// Use the same placement for the display list and its interactive targets.
public struct SiloScenePlacement: Sendable {
    public let origin: CGPoint
    public let scale: CGFloat
    public let clip: CGRect?

    public init(origin: CGPoint = .zero, scale: CGFloat = 1, clip: CGRect? = nil) {
        self.origin = origin
        self.scale = scale
        self.clip = clip
    }

    public func point(_ p: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + p.x * scale, y: origin.y + p.y * scale)
    }

    public func rect(_ r: CGRect) -> CGRect {
        CGRect(origin: point(r.origin), size: CGSize(width: r.width * scale, height: r.height * scale))
    }

    /// Returns nil for fully clipped elements. Keep the original rect for text alignment.
    public func visibleRect(_ r: CGRect) -> CGRect? {
        guard scale.isFinite, scale > 0, origin.x.isFinite, origin.y.isFinite, !r.isEmpty else { return nil }
        let bounds = rect(r)
        let visible = clip.map { bounds.intersection($0) } ?? bounds
        return visible.isEmpty ? nil : visible
    }
}

/// Encodes a SiloUI display list into an existing ZeroKit frame.
/// Reuse one renderer per page. The host retains control of the backdrop, hit regions and effects.
@MainActor
public final class SiloSceneRenderer {
    public struct Label {
        public let value: String
        public let frame: CGRect
        public let size: CGFloat
        public let alignment: Primitive.Alignment
        public let typography: Typography
        public let ink: Ink
        public let color: SIMD4<Float>
        public let clip: CGRect
    }

    private let palette: ((Ink) -> SIMD4<Float>)?
    private let insetBorders: Bool

    /// Override the host palette without losing per-element opacity.
    /// Set insetBorders to use ZeroKit's native rectangle border inside each outline.
    public init(insetBorders: Bool = false, palette: ((Ink) -> SIMD4<Float>)? = nil) {
        self.palette = palette
        self.insetBorders = insetBorders
    }

    private var condensedFaces: [Int: ZeroKitFontDescriptor] = [:]

    private func condensed(at size: CGFloat) -> ZeroKitFontDescriptor {
        let key = Int((size * 10).rounded())
        if let cached = condensedFaces[key] { return cached }
        let face = Self.condensedDescriptor(at: size)
        if condensedFaces.count >= 128 { condensedFaces.removeAll(keepingCapacity: true) }
        condensedFaces[key] = face
        return face
    }

    /// Supply the canvas texture pool for scenes with images. A custom text renderer can
    /// use the host's font metrics and baseline policy. All label geometry is in canvas points.
    public func draw(_ scene: Scene, into ctx: RenderContext,
                     placement: SiloScenePlacement = .init(), textures: TexturePool?,
                     typography: Typography = .terminal,
                     drawText: ((Label) -> Void)? = nil) {
        let f = placement.scale
        let point = placement.point
        let rect = placement.rect
        for element in scene.elements {
            guard let clip = placement.visibleRect(element.clip) else { continue }
            var color = palette?(element.ink) ?? Self.color(element.ink)
            color.w *= Float(min(1, max(0, element.intensity)))
            switch element.primitive {
            case let .fill(r):
                let bounds = rect(r)
                ctx.addRect(bounds, fill: color, clipPt: clip, bypassStyleTransform: true)
            case let .outline(r, width):
                // Native rectangle borders sit inside the frame, including their corners.
                if insetBorders {
                    ctx.addRect(rect(r), fill: .zero, border: color, borderWidthPt: Float(width * f),
                                clipPt: clip, bypassStyleTransform: true)
                    continue
                }
                let p = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
                         CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
                ctx.addPolyline(p.map(point), widthPt: Float(width * f), color: color, closed: true,
                                cap: .butt, clipPt: clip)
            case let .path(points, width):
                ctx.addPolyline(points.map(point), widthPt: Float(width * f), color: color,
                                cap: .butt, clipPt: clip)
            case let .hatch(r, spacing):
                let patternClip = clip.intersection(rect(r))
                guard !patternClip.isEmpty else { continue }
                for x in stride(from: r.minX - r.height, to: r.maxX, by: max(1, spacing)) {
                    ctx.addLine(from: point(CGPoint(x: x, y: r.maxY)),
                                to: point(CGPoint(x: x + r.height, y: r.minY)),
                                widthPt: Float(0.65 * f), color: color, cap: .butt, clipPt: patternClip)
                }
            case let .image(image, frame):
                let key = image.id.uuidString
                if let texture = textures?.texture(forKey: key) ?? textures?.uploadCGImage(image.pixels, forKey: key) {
                    ctx.addIconSprite(rect(frame), texture: texture, opacity: Float(element.intensity), clipPt: clip)
                }
            case let .text(value, frame, size, alignment):
                let faceStyle = element.typography ?? typography
                let target = rect(frame)
                let naturalSize = size * f
                let textClip = clip.intersection(target.insetBy(dx: -1, dy: -1))
                guard !target.isEmpty, !textClip.isEmpty else { continue }
                if let drawText {
                    drawText(Label(value: value, frame: target, size: naturalSize, alignment: alignment,
                                   typography: faceStyle, ink: element.ink, color: color, clip: textClip))
                    continue
                }
                let font: ZeroKitFontDescriptor = faceStyle == .terminal
                    ? .system(weight: PlatformFont.Weight.semibold.rawValue, design: .monospaced)
                    : condensed(at: naturalSize)
                let naturalWidth = ctx.atlas.measureWidth(text: value, descriptor: font, sizePt: naturalSize)
                let face = ctx.atlas.font(descriptor: font, sizePt: naturalSize)
                let height = CTFontGetAscent(face) + CTFontGetDescent(face)
                let shrink = min(1, target.width / max(naturalWidth, 1), target.height / max(height, 1))
                let textSize = naturalSize * shrink
                let width = ctx.atlas.measureWidth(text: value, descriptor: font, sizePt: textSize)
                let offset: CGFloat = switch alignment {
                case .leading: 0
                case .center: (target.width - width) / 2
                case .trailing: target.width - width
                }
                let x = Float(target.minX + max(0, offset))
                let y = Float(target.midY - height * shrink * 0.5)
                // Keep the pattern fixed to the line as the viewport moves.
                ctx.drawText(value, xPt: x, yPt: y, font: font,
                             sizePt: textSize, color: color, clipPt: textClip)
            }
        }
    }

    /// Resolve the same tint for host decorations such as a beam on a traced outline.
    public static func color(_ ink: Ink, intensity: Double = 1) -> SIMD4<Float> {
        let a = Float(min(1, max(0, intensity)))
        switch ink {
        case .background: return SIMD4(0.01, 0.044, 0.063, a)
        case .cyan: return SIMD4(0.28, 0.75, 0.92, a)
        case .phosphor: return SIMD4(0.26, 0.87, 0.69, a)
        case .highlight: return SIMD4(0.76, 0.94, 1, a)
        case .amber: return SIMD4(1, 0.89, 0.59, a)
        }
    }

    /// Preserve the OS's width, weight and optical-size axes without changing ZeroKit's global resolver.
    fileprivate static func condensedDescriptor(at size: CGFloat) -> ZeroKitFontDescriptor {
        let system = PlatformFont.systemFont(ofSize: size, weight: .medium, width: .condensed) as CTFont
        let values = CTFontCopyVariation(system) as? [NSNumber: NSNumber] ?? [:]
        var face = ZeroKitFontDescriptor.system(weight: PlatformFont.Weight.medium.rawValue)
        for (tag, value) in values { face.variationAxes[tag.uint32Value] = value.floatValue }
        return face
    }
}

extension SiloMetalSurface {
    static func resolvedCondensedFont(at size: CGFloat) -> CTFont {
        #if os(macOS)
        MacFontResolver.installIfNeeded()
        #else
        IOSFontResolver.installIfNeeded()
        #endif
        return SiloSceneRenderer.condensedDescriptor(at: size).makeCTFont(sizePt: size)
    }
}
