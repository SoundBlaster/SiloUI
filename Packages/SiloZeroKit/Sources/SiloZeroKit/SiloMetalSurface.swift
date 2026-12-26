import SiloCore
import SiloPhosphor
import CoreText
import SwiftUI
import UIKit
import ZeroKitCore
import ZeroKitIOS

/// Draws the same immutable display list as SiloCanvas using ZeroKit.
public struct SiloMetalSurface: UIViewRepresentable {
    public typealias Typography = SiloCore.Typography
    public let scene: SiloCore.Scene
    public let glow: Double
    public let typography: Typography
    public let motion: TraceMode
    public let lines: GlyphLines
    public let traceScope: String
    public let probe: MetalProbe?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(scene: SiloCore.Scene, glow: Double = 0.55, typography: Typography = .terminal,
                motion: TraceMode = .instant, lines: GlyphLines = GlyphLines(),
                traceScope: String = "", probe: MetalProbe? = nil) {
        self.scene = scene
        self.glow = min(1, max(0, glow))
        self.typography = typography
        self.motion = motion
        self.lines = lines
        self.traceScope = traceScope
        self.probe = probe
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeUIView(context: Context) -> UIView {
        do {
            let canvas = try ZeroKitIOSCanvasView(frame: .zero)
            context.coordinator.textures = canvas.sharedTexturePool
            probe?.canvas = canvas
            context.coordinator.probe = probe
            context.coordinator.update(scene, mode: reduceMotion ? .instant : motion, scope: traceScope)
            context.coordinator.lines = lines
            context.coordinator.glow = glow
            context.coordinator.typography = typography
            canvas.controller = context.coordinator
            canvas.followSystemAppearance = false
            canvas.isLightMode = false
            canvas.renderHooks = CompositorRenderHooks(overlay: { [weak coordinator = context.coordinator] pass in
                let count = coordinator?.finishFrame(pass) ?? 0
                coordinator?.probe?.captureIfRequested(pass)
                return count
            })
            return canvas
        } catch {
            let label = UILabel()
            label.text = "Metal unavailable: \(error.localizedDescription)"
            label.numberOfLines = 0
            return label
        }
    }

    public func updateUIView(_ view: UIView, context: Context) {
        guard let canvas = view as? ZeroKitIOSCanvasView else { return }
        if context.coordinator.probe !== probe {
            context.coordinator.probe?.canvas = nil
            probe?.canvas = canvas
            context.coordinator.probe = probe
        }
        let mode: TraceMode = reduceMotion ? .instant : motion
        guard context.coordinator.scene != scene || context.coordinator.glow != glow ||
                context.coordinator.mode != mode || context.coordinator.lines != lines ||
                context.coordinator.scope != traceScope ||
                context.coordinator.typography != typography else { return }
        context.coordinator.update(scene, mode: mode, scope: traceScope)
        context.coordinator.lines = lines
        context.coordinator.glow = glow
        context.coordinator.typography = typography
        canvas.requestRender()
    }

    @MainActor public final class Coordinator: ZeroKitIOSPageController {
        fileprivate var scene = SiloCore.Scene(size: .zero)
        fileprivate var glow = 0.0
        fileprivate var typography: Typography = .terminal
        fileprivate var textures: TexturePool?
        fileprivate weak var probe: MetalProbe?
        fileprivate var mode: TraceMode = .instant
        fileprivate var lines = GlyphLines()
        fileprivate var scope = ""
        private var glyphPass: GlyphLinePass?
        private var glyphSetupFailed = false
        private var glowPass: SceneGlowPass?
        private var condensedFaces: [Int: ZeroKitFontDescriptor] = [:]

        private func condensed(at size: CGFloat) -> ZeroKitFontDescriptor {
            let key = Int((size * 10).rounded())
            if let cached = condensedFaces[key] { return cached }
            let face = SiloMetalSurface.condensedDescriptor(at: size)
            if condensedFaces.count >= 128 { condensedFaces.removeAll(keepingCapacity: true) }
            condensedFaces[key] = face
            return face
        }

        private var history = Phosphor(sweepDuration: 0.23)
        private var settle = false

        fileprivate func update(_ next: SiloCore.Scene, mode: TraceMode, scope: String) {
            if scope != self.scope {
                history = Phosphor(sweepDuration: 0.23)
                self.scope = scope
            }
            scene = next
            self.mode = mode
            let now = CACurrentMediaTime()
            history.update(next, mode: mode, at: now)
            settle = history.isAnimating(at: now)
        }

        public func step(dt: Float, viewportPt: CGSize, safeArea: UIEdgeInsets, now: CFTimeInterval) -> Bool {
            // Submit the first fully settled frame before the display link suspends.
            guard settle else { return false }
            settle = history.isAnimating(at: now)
            return true
        }
        public func handleTap(id: String, pointPt: CGPoint) {}

        fileprivate func finishFrame(_ pass: CompositorPassContext) -> Int {
            guard scene.size.width > 0, scene.size.height > 0 else { return 0 }
            let logicalWidth = CGFloat(pass.viewportPx.x) / CGFloat(pass.scale)
            let logicalHeight = CGFloat(pass.viewportPx.y) / CGFloat(pass.scale)
            let fit = min(logicalWidth / scene.size.width, logicalHeight / scene.size.height)
            let device = pass.commandBuffer.device
            var count = 0
            if lines.strength > 0, !glyphSetupFailed {
                do {
                    if glyphPass == nil {
                        glyphPass = try GlyphLinePass(device: device, format: pass.targetTexture.pixelFormat)
                    }
                    count = glyphPass?.encode(pass, lines: lines, fit: fit) ?? 0
                } catch {
                    glyphSetupFailed = true
                    NSLog("SiloZeroKit glyph lines unavailable: %@", String(describing: error))
                }
            }
            guard glow > 0 else { return count }
            do {
                if glowPass == nil { glowPass = try SceneGlowPass(device: device) }
                return count + (glowPass?.encode(pass: pass, intensity: Float(glow),
                                                 sigma: Float(3.5 * fit) * pass.scale) ?? 0)
            } catch {
                NSLog("SiloZeroKit glow setup failed: %@", String(describing: error))
                return count
            }
        }

        public func buildScene(ctx: RenderContext, viewportPt: CGSize, safeArea: UIEdgeInsets, scale: Float,
                               isLightMode: Bool, activeTouchPt: CGPoint?, pressedID: String?) {
            guard scene.size.width > 0, scene.size.height > 0 else { return }
            let f = min(viewportPt.width / scene.size.width, viewportPt.height / scene.size.height)
            let origin = CGPoint(x: (viewportPt.width - scene.size.width * f) / 2,
                                 y: (viewportPt.height - scene.size.height * f) / 2)
            func point(_ p: CGPoint) -> CGPoint {
                CGPoint(x: origin.x + p.x * f, y: origin.y + p.y * f)
            }
            func rect(_ r: CGRect) -> CGRect {
                CGRect(origin: point(r.origin), size: CGSize(width: r.width * f, height: r.height * f))
            }
            let frame = history.frame(at: CACurrentMediaTime())
            for element in frame.elements {
                let clip = rect(element.clip)
                let color = Self.color(element.ink, intensity: element.intensity)
                switch element.primitive {
                case let .fill(r):
                    let bounds = rect(r)
                    ctx.addRect(bounds, fill: color, clipPt: clip, bypassStyleTransform: true)
                case let .outline(r, width):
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
                    let typography = element.typography ?? self.typography
                    let target = rect(frame)
                    let naturalSize = size * f
                    let font: ZeroKitFontDescriptor = typography == .terminal
                        ? .system(weight: UIFont.Weight.semibold.rawValue, design: .monospaced)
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
                    let textClip = clip.intersection(target.insetBy(dx: -1, dy: -1))
                    guard !textClip.isEmpty else { continue }
                    ctx.drawText(value, xPt: x, yPt: y, font: font,
                                 sizePt: textSize, color: color, clipPt: textClip)
                }
            }
        }

        private static func color(_ ink: Ink, intensity: Double) -> SIMD4<Float> {
            let a = Float(intensity)
            switch ink {
            case .background: return SIMD4(0.01, 0.044, 0.063, a)
            case .cyan: return SIMD4(0.28, 0.75, 0.92, a)
            case .phosphor: return SIMD4(0.26, 0.87, 0.69, a)
            case .highlight: return SIMD4(0.76, 0.94, 1, a)
            case .amber: return SIMD4(1, 0.89, 0.59, a)
            }
        }

    }
    /// Preserve the OS's width, weight and optical-size axes without changing ZeroKit's global resolver.
    private static func condensedDescriptor(at size: CGFloat) -> ZeroKitFontDescriptor {
        let system = UIFont.systemFont(ofSize: size, weight: .medium, width: .condensed) as CTFont
        let values = CTFontCopyVariation(system) as? [NSNumber: NSNumber] ?? [:]
        var face = ZeroKitFontDescriptor.system(weight: UIFont.Weight.medium.rawValue)
        for (tag, value) in values { face.variationAxes[tag.uint32Value] = value.floatValue }
        return face
    }

    static func resolvedCondensedFont(at size: CGFloat) -> CTFont {
        IOSFontResolver.installIfNeeded()
        return condensedDescriptor(at: size).makeCTFont(sizePt: size)
    }
}
