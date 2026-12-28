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
#endif
