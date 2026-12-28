import Metal
import MetalPerformanceShaders
import ZeroKitCore

/// Blurs the completed frame and screen-blends it over the sharp frame.
final class SceneGlowPass {
    private let device: MTLDevice
    private let library: MTLLibrary
    private var pipeline: MTLRenderPipelineState?
    private var pipelineFormat: MTLPixelFormat = .invalid
    private var source: MTLTexture?
    private var gaussian: MPSImageGaussianBlur?
    private var blurred: MTLTexture?

    init(device: MTLDevice) throws {
        self.device = device
        library = try device.makeLibrary(source: """
        #include <metal_stdlib>
        using namespace metal;
        struct VertexOut { float4 position [[position]]; float2 uv; };
        vertex VertexOut siloGlowVertex(uint id [[vertex_id]]) {
            float2 p = float2((id << 1) & 2, id & 2);
            return { float4(p * float2(2, -2) + float2(-1, 1), 0, 1), p };
        }
        fragment float4 siloGlowFragment(VertexOut in [[stage_in]],
                                          texture2d<float> scene [[texture(0)]],
                                          constant float &strength [[buffer(0)]]) {
            constexpr sampler sampleFilter(coord::normalized, filter::linear, address::clamp_to_edge);
            return float4(scene.sample(sampleFilter, in.uv).rgb * strength, 0);
        }
        """, options: nil)
    }

    func encode(pass: CompositorPassContext, intensity: Float, sigma: Float) -> Int {
        let target = pass.targetTexture
        guard target.width > 0, target.height > 0, sigma > 0 else { return 0 }
        do {
            let state = try pipelineState(format: target.pixelFormat)
            guard let (source, blurred) = textures(matching: target),
                  let blit = pass.commandBuffer.makeBlitCommandEncoder() else { return 0 }
            blit.copy(from: target, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(),
                      sourceSize: MTLSize(width: target.width, height: target.height, depth: 1),
                      to: source, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin())
            blit.endEncoding()
            if gaussian?.sigma != sigma { gaussian = MPSImageGaussianBlur(device: device, sigma: sigma) }
            guard let blur = gaussian else { return 0 }
            blur.edgeMode = .clamp
            blur.encode(commandBuffer: pass.commandBuffer, sourceTexture: source, destinationTexture: blurred)

            let descriptor = MTLRenderPassDescriptor()
            descriptor.colorAttachments[0].texture = target
            descriptor.colorAttachments[0].loadAction = .load
            descriptor.colorAttachments[0].storeAction = .store
            guard let encoder = pass.commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else { return 0 }
            encoder.setRenderPipelineState(state)
            encoder.setFragmentTexture(blurred, index: 0)
            var amount = intensity
            encoder.setFragmentBytes(&amount, length: MemoryLayout<Float>.size, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            return 1
        } catch {
            NSLog("SiloZeroKit glow render failed: %@", String(describing: error))
            return 0
        }
    }

    private func pipelineState(format: MTLPixelFormat) throws -> MTLRenderPipelineState {
        if let pipeline, pipelineFormat == format { return pipeline }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "siloGlowVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "siloGlowFragment")
        let color = descriptor.colorAttachments[0]!
        color.pixelFormat = format
        color.isBlendingEnabled = true
        color.rgbBlendOperation = .add
        color.sourceRGBBlendFactor = .one
        color.destinationRGBBlendFactor = .oneMinusSourceColor
        color.alphaBlendOperation = .add
        color.sourceAlphaBlendFactor = .zero
        color.destinationAlphaBlendFactor = .one
        let result = try device.makeRenderPipelineState(descriptor: descriptor)
        pipeline = result
        pipelineFormat = format
        return result
    }

    private func textures(matching target: MTLTexture) -> (MTLTexture, MTLTexture)? {
        if let source, let blurred, source.width == target.width, source.height == target.height,
           source.pixelFormat == target.pixelFormat { return (source, blurred) }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: target.pixelFormat,
                                                                   width: target.width,
                                                                   height: target.height, mipmapped: false)
        descriptor.storageMode = .private
        descriptor.usage = [.shaderRead, .shaderWrite, .renderTarget]
        guard let source = device.makeTexture(descriptor: descriptor),
              let blurred = device.makeTexture(descriptor: descriptor) else { return nil }
        self.source = source
        self.blurred = blurred
        return (source, blurred)
    }
}
