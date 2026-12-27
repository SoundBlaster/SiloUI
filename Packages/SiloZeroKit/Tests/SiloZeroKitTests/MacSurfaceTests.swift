#if os(macOS)
import AppKit
import Metal
import SiloCore
@testable import SiloZeroKit
import SwiftUI
import Testing

@MainActor
@Test(.enabled(if: MTLCreateSystemDefaultDevice() != nil))
func macSurfaceRendersTextAndGeometryAtBackingScale() throws {
    _ = NSApplication.shared
    let size = CGSize(width: 240, height: 72)
    var scene = SiloCore.Scene(size: size)
    scene.draw(.fill(CGRect(origin: .zero, size: size)), ink: .background)
    scene.draw(.outline(CGRect(x: 4, y: 4, width: 232, height: 64), width: 2),
               ink: .phosphor, traceID: "panel")
    scene.draw(.text("ПОИСК 01", in: CGRect(x: 20, y: 16, width: 200, height: 40),
                     size: 18, alignment: .center), ink: .highlight, typography: .terminal)
    let probe = MetalProbe()
    let host = NSHostingView(rootView: SiloMetalSurface(scene: scene, probe: probe))
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    defer { window.close() }
    window.backgroundColor = .systemIndigo
    window.isOpaque = true
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    #expect(window.backgroundColor == .systemIndigo)
    #expect(window.isOpaque)
    let canvas = try #require(probe.canvas)
    for scale in [1, 2] {
        let frame = try canvas.captureHeadlessSnapshot(scaleOverride: Float(scale))
        #expect(frame.image.width == 240 * scale)
        #expect(frame.image.height == 72 * scale)
        #expect(frame.scene.cachedTotalGlyphQuads >= 7)
        #expect(frame.scene.cachedTotalUIInstances > 1)
        #expect(frame.metrics.drawCalls > 0)
        #expect(frame.scene.skipDefaultBackdrop)
        #expect(frame.scene.clearColor.w == 0)
        // Only the caption can light the interior of this crop.
        let crop = try #require(frame.image.cropping(to: CGRect(x: 40 * scale, y: 20 * scale,
                                                                width: 160 * scale, height: 32 * scale)))
        var luma = [UInt8](repeating: 0, count: crop.width * crop.height)
        try luma.withUnsafeMutableBytes { bytes in
            let context = try #require(CGContext(data: bytes.baseAddress, width: crop.width, height: crop.height,
                                                 bitsPerComponent: 8, bytesPerRow: crop.width,
                                                 space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
            context.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
        }
        #expect(luma.contains { $0 > 120 })
        #expect(luma.contains { $0 < 60 })
    }
}
#endif
