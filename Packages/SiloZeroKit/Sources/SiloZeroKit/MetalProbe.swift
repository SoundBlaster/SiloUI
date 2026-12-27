import CoreGraphics
import Foundation
import QuartzCore
@preconcurrency import Metal
import ZeroKitCore
#if os(macOS)
import ZeroKitMac
typealias MetalCanvas = ZeroKitCanvasView
#else
import ZeroKitIOS
typealias MetalCanvas = ZeroKitIOSCanvasView
#endif

/// Optional instrumentation for one surface. No texture readback during normal rendering.
@MainActor public final class MetalProbe {
    weak var canvas: MetalCanvas?
    private var capture: (@MainActor @Sendable (CGImage?) -> Void)?

    public init() {}

    public var isIdle: Bool? { canvas?.isIdleSuspended }

    private var frames = 0
    private var first: CFTimeInterval = 0
    private var last: CFTimeInterval = 0
    private var dimensions = SIMD2<Int>.zero

    public func reset() {
        frames = 0
        first = 0
        last = 0
        canvas?.compositor.timingRing.reset()
    }

    /// Latest rolling GPU/presentation window, reported by the ZeroKit compositor.
    public func metrics() -> [String: Double] {
        guard let canvas else { return [:] }
        let stats = canvas.compositor.timingRing.summary()
        return ["encodedFrames": Double(frames),
                "encodedHz": last > first ? Double(frames - 1) / (last - first) : 0,
                "pixelWidth": Double(dimensions.x), "pixelHeight": Double(dimensions.y),
                "windowSubmissions": Double(stats.sampleCount),
                "presentedP50ms": stats.p50PresentedMs, "presentedP95ms": stats.p95PresentedMs,
                "gpuMeanMs": stats.avgGpuMs, "gpuP95ms": stats.p95GpuMs,
                "vsyncsBelowMaximumRefresh": Double(stats.droppedFrames),
                "drawCallsLast": Double(canvas.compositor.lastMetrics.drawCalls)]
    }

    /// Request one copy of the SDR color attachment, after glow and before presentation.
    public func snapshot(_ receive: @escaping @MainActor @Sendable (CGImage?) -> Void) {
        guard let canvas, capture == nil else { receive(nil); return }
        capture = receive
        canvas.requestRender()
    }

    func captureIfRequested(_ pass: CompositorPassContext) {
        last = CACurrentMediaTime()
        if frames == 0 { first = last }
        frames += 1
        dimensions = pass.viewportPx
        guard let receive = capture else { return }
        capture = nil
        let target = pass.targetTexture
        let width = target.width, height = target.height
        let stride = (width * 4 + 255) & ~255
        guard target.pixelFormat == .bgra8Unorm,
              let destination = pass.commandBuffer.device.makeBuffer(length: stride * height, options: .storageModeShared),
              let blit = pass.commandBuffer.makeBlitCommandEncoder() else { receive(nil); return }
        blit.copy(from: target, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(),
                  sourceSize: MTLSize(width: width, height: height, depth: 1),
                  to: destination, destinationOffset: 0, destinationBytesPerRow: stride,
                  destinationBytesPerImage: stride * height)
        blit.endEncoding()
        pass.commandBuffer.addCompletedHandler { buffer in
            guard buffer.status == .completed else {
                Task { @MainActor in receive(nil) }
                return
            }
            let pixels = Data(bytes: destination.contents(), count: stride * height)
            Task { @MainActor in
                guard let provider = CGDataProvider(data: pixels as CFData),
                      let color = CGColorSpace(name: CGColorSpace.displayP3) else { receive(nil); return }
                #if os(macOS)
                let alpha = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)
                #else
                let alpha = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue)
                #endif
                receive(CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                bytesPerRow: stride, space: color, bitmapInfo: [.byteOrder32Little, alpha],
                                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
            }
        }
    }
}
