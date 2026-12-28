#if os(macOS)
import AppKit
import SwiftUI
import ZeroKitMac
import ZeroKitCore
import SiloCore

/// Retain one instance per canvas. Coordinates use the same points as hit regions.
@MainActor
public final class SiloInteractiveEffects {
    public var glow = 0.0
    public var lines = 0.0
    public var opaqueMenu = CGRect.zero
    private var glyphs: GlyphLinePass?
    private var bloom: SceneGlowPass?
    private var failed = false

    public init() {}

    public func install(on canvas: ZeroKitCanvasView) {
        canvas.metalLayer.framebufferOnly = false
        canvas.renderHooks = CompositorRenderHooks(overlay: { [weak self] pass in
            self?.finish(pass) ?? 0
        })
    }

    private func finish(_ pass: CompositorPassContext) -> Int {
        guard !failed else { return 0 }
        var count = 0
        let device = pass.commandBuffer.device
        do {
            if lines > 0 {
                if glyphs == nil { glyphs = try GlyphLinePass(device: device, format: pass.targetTexture.pixelFormat) }
                for layer in [RenderLayer.baseChrome, .glassChrome, .menuOverlay] {
                    count += glyphs?.encode(pass, lines: GlyphLines(strength: lines), fit: 1,
                                            target: layer, excluding: layer == .menuOverlay ? .zero : opaqueMenu) ?? 0
                }
            }
            if glow > 0 {
                if bloom == nil { bloom = try SceneGlowPass(device: device) }
                count += bloom?.encode(pass: pass, intensity: Float(min(1, glow)), sigma: 3.5 * pass.scale) ?? 0
            }
        } catch {
            failed = true
            NSLog("SiloUI interactive effects unavailable: %@", String(describing: error))
        }
        return count
    }
}


/// A window-sized ZeroKit surface. The controller owns scene construction and input.
/// SwiftUI keeps the controller alive across updates (ZeroKit's delegate is weak).
@MainActor
public struct SiloInteractiveSurface<Page: ZeroKitPageController>: NSViewRepresentable {
    private let makePage: () -> Page
    private let update: (Page, ZeroKitCanvasView) -> Void

    public init(makePage: @escaping () -> Page,
                update: @escaping (Page, ZeroKitCanvasView) -> Void) {
        self.makePage = makePage
        self.update = update
    }

    public func makeCoordinator() -> Page { makePage() }

    public func makeNSView(context: Context) -> NSView {
        do {
            let canvas = try ZeroKitCanvasView(frame: .zero)
            canvas.followSystemAppearance = false
            canvas.isLightMode = false
            canvas.controller = context.coordinator
            Task { @MainActor [weak canvas] in
                guard let canvas, let window = canvas.window, canvas.controller != nil else { return }
                window.makeFirstResponder(canvas)
            }
            return canvas
        } catch {
            return NSTextField(wrappingLabelWithString: "Metal unavailable: \(error.localizedDescription)")
        }
    }

    public func updateNSView(_ view: NSView, context: Context) {
        guard let canvas = view as? ZeroKitCanvasView else { return }
        update(context.coordinator, canvas)
        canvas.requestRender()
    }

    public static func dismantleNSView(_ view: NSView, coordinator: Page) {
        (view as? ZeroKitCanvasView)?.controller = nil
    }
}
#endif
