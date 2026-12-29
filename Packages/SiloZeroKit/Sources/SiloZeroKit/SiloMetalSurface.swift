import SiloCore
import SiloPhosphor
import SwiftUI
import ZeroKitCore
#if os(macOS)
import AppKit
import ZeroKitMac
#else
import UIKit
import ZeroKitIOS
#endif

/// Draws the same immutable display list as SiloCanvas using ZeroKit.
@MainActor public struct SiloMetalSurface {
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

    private func makeCanvas(_ coordinator: Coordinator) throws -> MetalCanvas {
        // ZeroKit's default compositor shares its atlas and texture pool per Metal device.
        let canvas = try MetalCanvas(frame: .zero)
        #if os(macOS)
        // Glow and the optional snapshot blit both read back the completed attachment.
        canvas.metalLayer.framebufferOnly = false
        #endif
        coordinator.textures = canvas.sharedTexturePool
        probe?.canvas = canvas
        coordinator.probe = probe
        coordinator.update(scene, mode: reduceMotion ? .instant : motion, scope: traceScope)
        coordinator.lines = lines
        coordinator.glow = glow
        coordinator.typography = typography
        canvas.controller = coordinator
        canvas.followSystemAppearance = false
        canvas.isLightMode = false
        canvas.renderHooks = CompositorRenderHooks(overlay: { [weak coordinator] pass in
            let count = coordinator?.finishFrame(pass) ?? 0
            coordinator?.probe?.captureIfRequested(pass)
            return count
        })
        return canvas
    }

    private func updateCanvas(_ canvas: MetalCanvas, coordinator: Coordinator) {
        if coordinator.probe !== probe {
            coordinator.probe?.canvas = nil
            probe?.canvas = canvas
            coordinator.probe = probe
        }
        let mode: TraceMode = reduceMotion ? .instant : motion
        guard coordinator.scene != scene || coordinator.glow != glow ||
                coordinator.mode != mode || coordinator.lines != lines ||
                coordinator.scope != traceScope ||
                coordinator.typography != typography else { return }
        coordinator.update(scene, mode: mode, scope: traceScope)
        coordinator.lines = lines
        coordinator.glow = glow
        coordinator.typography = typography
        canvas.requestRender()
    }

    @MainActor public final class Coordinator {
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
        private let renderer = SiloSceneRenderer()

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

        fileprivate func animate(at now: CFTimeInterval) -> Bool {
            // Submit the first fully settled frame before the display link suspends.
            guard settle else { return false }
            settle = history.isAnimating(at: now)
            return true
        }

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

        fileprivate func draw(into ctx: RenderContext, viewportPt: CGSize) {
            guard scene.size.width > 0, scene.size.height > 0 else { return }
            let f = min(viewportPt.width / scene.size.width, viewportPt.height / scene.size.height)
            let origin = CGPoint(x: (viewportPt.width - scene.size.width * f) / 2,
                                 y: (viewportPt.height - scene.size.height * f) / 2)
            renderer.draw(history.frame(at: CACurrentMediaTime()), into: ctx,
                          placement: SiloScenePlacement(origin: origin, scale: f),
                          textures: textures, typography: typography)
        }
    }
}

#if os(macOS)
extension SiloMetalSurface: NSViewRepresentable {
    public func makeNSView(context: Context) -> NSView {
        do {
            let canvas = try makeCanvas(context.coordinator)
            let host = CanvasHost(frame: .zero)
            canvas.autoresizingMask = [.width, .height]
            host.addSubview(canvas)
            return host
        } catch {
            return NSTextField(wrappingLabelWithString: "Metal unavailable: \(error.localizedDescription)")
        }
    }

    public func updateNSView(_ view: NSView, context: Context) {
        guard let canvas = view.subviews.first as? MetalCanvas else { return }
        updateCanvas(canvas, coordinator: context.coordinator)
    }
}

/// ZeroKit sets window-wide defaults on attachment. Keep the embedding window's chrome and backdrop.
private final class CanvasHost: NSView {
    private var backdrop: (opaque: Bool, color: NSColor)?

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        backdrop = newWindow.map { ($0.isOpaque, $0.backgroundColor) }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, let backdrop else { return }
        window.backgroundColor = backdrop.color
        window.isOpaque = backdrop.opaque
        self.backdrop = nil
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

extension SiloMetalSurface.Coordinator: ZeroKitPageController {
    public func step(dt: Float, viewportPt: CGSize, now: CFTimeInterval) -> Bool {
        animate(at: now)
    }

    public func handleAction(id: String, pointPt: CGPoint, modifiers: KeyModifiers, clickCount: Int) {}

    public func buildScene(ctx: RenderContext, viewportPt: CGSize, scale: Float, isLightMode: Bool,
                           hoveredID: String?, focusedID: String?, pointerPt: CGPoint?) {
        ctx.skipDefaultBackdrop = true
        ctx.clearColor = .zero
        draw(into: ctx, viewportPt: viewportPt)
    }
}
#else
extension SiloMetalSurface: UIViewRepresentable {
    public func makeUIView(context: Context) -> UIView {
        do {
            return try makeCanvas(context.coordinator)
        } catch {
            let label = UILabel()
            label.text = "Metal unavailable: \(error.localizedDescription)"
            label.numberOfLines = 0
            return label
        }
    }

    public func updateUIView(_ view: UIView, context: Context) {
        guard let canvas = view as? MetalCanvas else { return }
        updateCanvas(canvas, coordinator: context.coordinator)
    }
}

extension SiloMetalSurface.Coordinator: ZeroKitIOSPageController {
    public func step(dt: Float, viewportPt: CGSize, safeArea: UIEdgeInsets, now: CFTimeInterval) -> Bool {
        animate(at: now)
    }

    public func handleTap(id: String, pointPt: CGPoint) {}

    public func buildScene(ctx: RenderContext, viewportPt: CGSize, safeArea: UIEdgeInsets, scale: Float,
                           isLightMode: Bool, activeTouchPt: CGPoint?, pressedID: String?) {
        draw(into: ctx, viewportPt: viewportPt)
    }
}
#endif
