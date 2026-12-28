import Metal
import SiloCore
import ZeroKitCore

/// Modulate only the ink already shaped by ZeroKit. Use its glyph quads, per-page
/// atlas coverage and clip rectangles, before spatial bloom. No screen-sized mask.
final class GlyphLinePass {
    private let state: MTLRenderPipelineState
    private let format: MTLPixelFormat

    init(device: MTLDevice, format: MTLPixelFormat) throws {
        self.format = format
        let library = try device.makeLibrary(source: Self.source, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "siloLineVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "siloLineFragment")
        let color = descriptor.colorAttachments[0]!
        color.pixelFormat = format
        color.isBlendingEnabled = true
        color.sourceRGBBlendFactor = .zero
        color.destinationRGBBlendFactor = .oneMinusSourceAlpha
        color.sourceAlphaBlendFactor = .zero
        color.destinationAlphaBlendFactor = .one
        state = try device.makeRenderPipelineState(descriptor: descriptor)
    }

    func encode(_ pass: CompositorPassContext, lines: GlyphLines, fit: CGFloat,
                target: RenderLayer = .baseChrome, excluding rect: CGRect = .zero) -> Int {
        let layer = target.rawValue
        guard lines.strength > 0, format == pass.targetTexture.pixelFormat,
              pass.scene.layerGlyphs.indices.contains(layer),
              !pass.scene.layerGlyphs[layer].isEmpty,
              MemoryLayout<GlyphInstanceGPU>.stride == 8 * MemoryLayout<SIMD4<Float>>.stride else { return 0 }

        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = pass.targetTexture
        descriptor.colorAttachments[0].loadAction = .load
        descriptor.colorAttachments[0].storeAction = .store
        guard let encoder = pass.commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else { return 0 }
        encoder.label = "SiloUI • Glyph lines"
        encoder.setRenderPipelineState(state)
        let pitch = max(3, (Float(GlyphLines.pitch * fit) * pass.scale).rounded())
        var params = SIMD4<Float>(Float(pass.viewportPx.x), Float(pass.viewportPx.y), pitch, Float(lines.strength))
        encoder.setVertexBytes(&params, length: MemoryLayout.size(ofValue: params), index: 1)
        var hidden = SIMD4(Float(rect.minX), Float(rect.minY), Float(rect.maxX), Float(rect.maxY)) * pass.scale
        encoder.setFragmentBytes(&hidden, length: MemoryLayout.size(ofValue: hidden), index: 0)
        var draws = 0
        for (page, glyphs) in pass.scene.layerGlyphs[layer].enumerated() {
            guard !glyphs.isEmpty, let atlas = pass.compositor.atlas.texture(forPage: page) else { continue }
            encoder.setFragmentTexture(atlas, index: 0)
            // Keep inline vertex data below Metal's 4 KiB limit. No in-flight buffer reuse.
            let stride = MemoryLayout<GlyphInstanceGPU>.stride
            glyphs.withUnsafeBytes { bytes in
                guard let base = bytes.baseAddress else { return }
                var index = 0
                while index < glyphs.count {
                    let count = min(4095 / stride, glyphs.count - index)
                    encoder.setVertexBytes(base.advanced(by: index * stride), length: count * stride, index: 0)
                    encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: count)
                    index += count
                    draws += 1
                }
            }
        }
        encoder.endEncoding()
        return draws
    }

    private static let source = """
    #include <metal_stdlib>
    using namespace metal;

    // Layout of the flat glyph instances in the pinned ZeroKit revision.
    struct Instance {
        float4 rect, uv, color, clip, flags, transform, card0, card1;
    };
    struct Out {
        float4 pos [[position]];
        float2 uv;
        float4 clip [[flat]];
        float3 pattern [[flat]];
    };
    vertex Out siloLineVertex(uint v [[vertex_id]], uint i [[instance_id]],
                               device const Instance* glyphs [[buffer(0)]],
                               constant float4& params [[buffer(1)]]) {
        Instance g = glyphs[i];
        float2 corner = float2(v & 1, v >> 1);
        float2 px = g.rect.xy + corner * g.rect.zw;
        float2 ndc = px / params.xy * float2(2, -2) + float2(-1, 1);
        float depth = params.w * (0.52 + 0.38 * saturate((-g.flags.w - 10.0) / 7.0));
        // Skip full-color glyphs and reversed text on illuminated headers.
        float visible = (g.flags.x < 0.5 && length(g.color.rgb) > 0.20) ? g.color.a : 0.0;
        return {float4(ndc, 0, 1), mix(g.uv.xy, g.uv.zw, corner), g.clip,
                float3(params.z, depth * visible, g.flags.y)};
    }
    fragment float4 siloLineFragment(Out in [[stage_in]], texture2d<float> atlas [[texture(0)]],
                                     constant float4& hidden [[buffer(0)]]) {
        float2 p = in.pos.xy;
        if (all(p >= hidden.xy) && all(p < hidden.zw)) discard_fragment();
        // ZeroKit encodes an unbounded glyph clip as a zero vector.
        if (any(in.clip.zw != 0.0) &&
            (any(p < in.clip.xy) || any(p > in.clip.xy + abs(in.clip.zw)))) discard_fragment();
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        float4 texel = atlas.sample(s, in.uv);
        float coverage = in.pattern.z > 0.5 ? texel.r : texel.a;
        float row = (p.y - 0.5 - round(in.clip.y)) / in.pattern.x;
        float gap = 1.0 - smoothstep(0.02, 0.33, abs(row - round(row)));
        return float4(0, 0, 0, in.pattern.y * gap * coverage);
    }
    """
}
