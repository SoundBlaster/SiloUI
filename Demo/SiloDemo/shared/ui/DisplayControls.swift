import SiloCore
import SiloPhosphor
import SwiftUI

struct SiloEffects: Sendable {
    var mode: TraceMode = .beam
    var lines = GlyphLines()
}

extension EnvironmentValues {
    @Entry var siloEffects = SiloEffects()
}

struct DisplayLabel: View {
    let title: String
    let renderer: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(title).fontWeight(.semibold)
            Spacer()
            Text(renderer.uppercased())
                .font(.system(.caption2, design: .monospaced, weight: .medium))
                .tracking(1.6)
                .foregroundStyle(LabStyle.dim)
        }
        .font(.subheadline)
        .padding(.horizontal, 3)
    }
}

struct GlowSlider: View {
    @Binding var value: Double

    var body: some View {
        EffectSlider(title: "Glow", symbol: "sun.max", id: "glow", value: $value)
    }
}

struct EffectSlider: View {
    let title: String
    let symbol: String
    let id: String
    @Binding var value: Double

    var body: some View {
        HStack(spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .fixedSize()
            Slider(value: $value)
                .accessibilityLabel(title)
                .accessibilityIdentifier(id)
            Text(value.formatted(.percent.precision(.fractionLength(0))))
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(LabStyle.dim)
                .frame(minWidth: 42, alignment: .trailing)
                .accessibilityIdentifier(id + "Value")
        }
    }
}
