import SiloCore
import SiloZeroKit
import Testing
import Foundation

@Test func placementClipsTargetsInHostPoints() {
    let placement = SiloScenePlacement(origin: CGPoint(x: 20, y: 30), scale: 2,
                                       clip: CGRect(x: 40, y: 35, width: 80, height: 40))
    let key = CGRect(x: 5, y: 5, width: 20, height: 20)
    #expect(placement.rect(key) == CGRect(x: 30, y: 40, width: 40, height: 40))
    #expect(placement.visibleRect(key) == CGRect(x: 40, y: 40, width: 30, height: 35))
    #expect(placement.visibleRect(key.offsetBy(dx: 60, dy: 0)) == nil)
    #expect(SiloScenePlacement(scale: 0).visibleRect(key) == nil)
    #expect(SiloScenePlacement(scale: .infinity).visibleRect(key) == nil)
}

#if os(macOS)
import AppKit
import Metal
import ZeroKitCore
import ZeroKitMac

@MainActor
private final class EmbeddedPage: ZeroKitPageController {
    var testOutline = false
    var renderer = SiloSceneRenderer()
    var labels: [SiloSceneRenderer.Label] = []

    func step(dt: Float, viewportPt: CGSize, now: CFTimeInterval) -> Bool { false }
    func handleAction(id: String, pointPt: CGPoint, modifiers: KeyModifiers, clickCount: Int) {}

    func buildScene(ctx: RenderContext, viewportPt: CGSize, scale: Float, isLightMode: Bool,
                    hoveredID: String?, focusedID: String?, pointerPt: CGPoint?) {
        ctx.skipDefaultBackdrop = true
        ctx.clearColor = SIMD4(0, 0, 0, 1)
        // Existing host geometry must survive encoding the child.
        ctx.addRect(CGRect(x: 2, y: 2, width: 8, height: 8), fill: SIMD4(1, 0, 0, 1))
        let key = CGRect(x: 0, y: 0, width: 40, height: 20)
        var scene = SiloCore.Scene(size: key.size)
        scene.draw(.fill(key), ink: .phosphor)
        if testOutline { scene.draw(.outline(key, width: 1), ink: .amber) }
        scene.draw(.text("PIN", in: key, size: 11, alignment: .center), ink: .amber, intensity: 0.5,
                   typography: .condensed, clip: key.insetBy(dx: 3, dy: 2))
        let placement = SiloScenePlacement(origin: CGPoint(x: 20, y: 20), scale: 2,
                                           clip: CGRect(x: 50, y: 20, width: 60, height: 40))
        labels.removeAll()
        renderer.draw(scene, into: ctx, placement: placement, textures: nil) { self.labels.append($0) }
        if let rect = placement.visibleRect(key) {
            ctx.registerHit(HitRegion(id: "pin", rectPt: rect, label: "PIN"))
        }
    }
}

@MainActor
@Test(.enabled(if: MTLCreateSystemDefaultDevice() != nil))
func embeddedSceneKeepsHostAndAlignsClipWithHitRegion() throws {
    _ = NSApplication.shared
    let page = EmbeddedPage()
    let canvas = try ZeroKitCanvasView(frame: CGRect(x: 0, y: 0, width: 130, height: 80))
    canvas.controller = page
    for scale: Float in [1, 2] {
        let snapshot = try canvas.captureHeadlessSnapshot(scaleOverride: scale)
        let image = NSBitmapImageRep(cgImage: snapshot.image)
        let k = Int(scale)
        #expect((image.colorAt(x: 6 * k, y: 6 * k)?.redComponent ?? 0) > 0.8)
        for x in [30, 49, 50, 85, 99, 100, 110] {
            let lit = (image.colorAt(x: x * k, y: 40 * k)?.greenComponent ?? 0) > 0.5
            let hit = snapshot.scene.hitTest(pointPt: CGPoint(x: x, y: 40))
            #expect(lit == (50..<100).contains(x))
            #expect(lit == (hit?.id == "pin"))
        }
        let label = try #require(page.labels.first)
        #expect(page.labels.count == 1)
        #expect(label.frame == CGRect(x: 20, y: 20, width: 80, height: 40))
        #expect(label.clip == CGRect(x: 50, y: 24, width: 44, height: 32))
        #expect(label.value == "PIN" && label.size == 22 && label.typography == .condensed)
    }
    page.renderer = SiloSceneRenderer { _ in SIMD4(0.1, 0.2, 0.3, 0.8) }
    _ = try canvas.captureHeadlessSnapshot()
    #expect(page.labels.first?.ink == .amber)
    #expect(page.labels.first?.color == SIMD4<Float>(0.1, 0.2, 0.3, 0.4))
}

@MainActor
@Test(.enabled(if: MTLCreateSystemDefaultDevice() != nil))
func nativeOutlineStaysInsideScaledFrameAndRespectsViewport() throws {
    _ = NSApplication.shared
    let page = EmbeddedPage()
    page.testOutline = true
    page.renderer = SiloSceneRenderer(insetBorders: true) { $0 == .amber ? SIMD4(1, 0, 0, 1) : SIMD4(0, 1, 0, 1) }
    let canvas = try ZeroKitCanvasView(frame: CGRect(x: 0, y: 0, width: 130, height: 80))
    canvas.controller = page
    for scale: Float in [1, 2] {
        let snapshot = try canvas.captureHeadlessSnapshot(scaleOverride: scale)
        let image = NSBitmapImageRep(cgImage: snapshot.image)
        func red(_ x: Int, _ y: Int) throws -> CGFloat {
            try #require(image.colorAt(x: x * Int(scale), y: y * Int(scale))).redComponent
        }
        #expect(try red(49, 20) < 0.1)
        #expect(try red(50, 20) > 0.8)
        // The top stroke includes an antialiased edge. The viewport clips it
        // without adding a vertical stroke at the viewport's left boundary.
        #expect(try red(50, 22) == red(70, 22))
        #expect(try red(50, 40) < 0.1)
        #expect(try red(98, 40) > 0.8)
        #expect(try red(100, 40) < 0.1)
    }
}
#endif
