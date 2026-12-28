#if os(macOS)
import AppKit
import Metal
import SwiftUI
import Testing
import SiloZeroKit
import ZeroKitCore
import ZeroKitMac

@MainActor
private final class TestPage: ZeroKitPageController {
    var pressed: String?
    func step(dt: Float, viewportPt: CGSize, now: CFTimeInterval) -> Bool { false }
    func handleAction(id: String, pointPt: CGPoint, modifiers: KeyModifiers, clickCount: Int) {
        pressed = id
    }
    func buildScene(ctx: RenderContext, viewportPt: CGSize, scale: Float, isLightMode: Bool,
                    hoveredID: String?, focusedID: String?, pointerPt: CGPoint?) {
        ctx.skipDefaultBackdrop = true
        ctx.clearColor = SIMD4(0, 0, 0, 1)
        for (i, layer) in [RenderLayer.baseChrome, .glassChrome, .menuOverlay].enumerated() {
            ctx.withLayer(layer) {
                ctx.drawText("TEST", xPt: Float(i * 80), yPt: 10, role: .monoMedium,
                             sizePt: 18, color: SIMD4(1, 1, 1, 1))
            }
        }
        ctx.registerHit(HitRegion(id: "action", rectPt: CGRect(origin: .zero, size: viewportPt),
                                  role: .button, label: "Search"))
    }
}

@MainActor
@Test(.enabled(if: MTLCreateSystemDefaultDevice() != nil))
func interactiveSurfaceKeepsPageAndDispatchesActions() throws {
    _ = NSApplication.shared
    weak var attached: ZeroKitCanvasView?
    let surface = SiloInteractiveSurface(makePage: { TestPage() }) { _, canvas in attached = canvas }
    let host = NSHostingView(rootView: surface)
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 240, height: 72),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    defer { window.close() }
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    let canvas = try #require(attached)
    let page = try #require(canvas.controller as? TestPage)
    let scene = try canvas.captureHeadlessSnapshot().scene
    let point = CGPoint(x: 30, y: 20)
    let hit = try #require(scene.hitTest(pointPt: point))
    canvas.installSceneForTesting(scene)
    canvas.performAccessibilityPress(regionID: hit.id, centerPt: point)
    #expect(page.pressed == "action")
}

@MainActor
@Test(.enabled(if: MTLCreateSystemDefaultDevice() != nil))
func effectsRespectMenuOcclusionAndBypass() throws {
    _ = NSApplication.shared
    let canvas = try ZeroKitCanvasView(frame: CGRect(x: 0, y: 0, width: 240, height: 72))
    let page = TestPage()
    canvas.controller = page
    let effects = SiloInteractiveEffects()
    effects.install(on: canvas)
    func pixels() throws -> [Data] {
        let image = try canvas.captureHeadlessSnapshot(scaleOverride: 1, timeOverride: 0).image
        return try (0..<3).map { i in
            let crop = try #require(image.cropping(to: CGRect(x: i * 80, y: 0, width: 80, height: 72)))
            return try #require(NSBitmapImageRep(cgImage: crop).representation(using: .png, properties: [:]))
        }
    }
    let plain = try pixels()
    effects.lines = 1
    let striped = try pixels()
    for i in 0..<3 { #expect(plain[i] != striped[i]) }
    effects.opaqueMenu = canvas.bounds
    let menu = try pixels()
    #expect(menu[0] == plain[0] && menu[1] == plain[1] && menu[2] == striped[2])
    effects.lines = 0
    effects.glow = 1
    #expect(try pixels() != plain)
    effects.glow = 0
    #expect(try pixels() == plain)
    withExtendedLifetime(page) {}
}
#endif
