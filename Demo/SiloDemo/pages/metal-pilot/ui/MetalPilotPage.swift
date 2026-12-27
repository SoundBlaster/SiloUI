import SiloCanvas
import SiloCore
import SiloPhosphor
import SwiftUI
import SiloZeroKit

enum PilotScene {
    static func make(open: Bool) -> SiloCore.Scene {
        var scene = SiloCore.Scene(size: CGSize(width: 360, height: 174))
        scene.draw(.fill(CGRect(x: 0, y: 0, width: 360, height: 174)), ink: .background)
        scene.draw(.fill(CGRect(x: 14, y: 15, width: 332, height: 29)), ink: .cyan)
        scene.draw(.text("SILOUI  /  SYSTEM STATUS", in: CGRect(x: 24, y: 17, width: 285, height: 24),
                         size: 14, alignment: .leading), ink: .background)
        let panel = CGRect(x: 14, y: 52, width: 332, height: 106)
        scene.draw(.outline(panel, width: 1.5), ink: .phosphor, traceID: "panel")
        scene.draw(.text("MECHANICAL  /  LEVEL 142",
                         in: CGRect(x: 26, y: 60, width: 295, height: 22),
                         size: 13, alignment: .leading), ink: .phosphor)
        scene.draw(.text(open ? "LIFT 04 IS BACK ONLINE" : "LIFT 04 IS OFFLINE",
                         in: CGRect(x: 26, y: 91, width: 305, height: 30),
                         size: 19, alignment: .leading), ink: .highlight)
        let row = CGRect(x: panel.minX, y: 130, width: panel.width, height: 18).insetBy(dx: 12, dy: 0)
        let mark = CGRect(x: row.maxX - 24, y: row.midY - 8.5, width: 24, height: 17)
        let label = CGRect(x: row.minX, y: row.minY, width: mark.minX - row.minX - 12, height: row.height)
        scene.draw(.text(open ? "STATUS  /  ACTIVE" : "STATUS  /  STANDBY",
                         in: label, size: 11, alignment: .leading), ink: .cyan)
        scene.draw(.path([CGPoint(x: mark.minX, y: mark.minY + 6), CGPoint(x: mark.minX + 11, y: mark.maxY),
                          CGPoint(x: mark.maxX, y: mark.minY)], width: 2.5),
                   ink: open ? .phosphor : .amber, intensity: 0.72, traceID: "status")
        return scene
    }
}

struct MetalPilotPage: View {
    @State private var open = true
    @Binding var effects: SiloEffects
    @State private var glow = 0.4
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 650
            let stack = wide ? AnyLayout(HStackLayout(spacing: 18)) : AnyLayout(VStackLayout(spacing: 18))
            ScrollView {
                VStack(spacing: 12) {
                    Text("ONE SCENE · TWO RENDERERS")
                        .font(.system(.caption, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(.secondary)
                    stack {
                        display("Canvas", symbol: "square.grid.3x3") {
                            SiloSurface(scene: PilotScene.make(open: open), glow: glow, lines: effects.lines)
                        }
                        display("ZeroKit / Metal", symbol: "cpu") {
                            SiloMetalSurface(scene: PilotScene.make(open: open), glow: glow,
                                             motion: effects.mode, lines: effects.lines,
                                             traceScope: effects.mode == .beam && open ? "active" : "standby")
                        }
                    }
                    Picker("Metal effect", selection: $effects.mode) {
                        Text("Instant").tag(TraceMode.instant)
                        Text("Persistence").tag(TraceMode.persistence)
                        Text("Beam").tag(TraceMode.beam)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("pilot.motion")
                    .disabled(reduced)
                    EffectSlider(title: "Lines", symbol: "text.justify", id: "pilot.lines",
                                 value: Binding(get: { effects.lines.strength },
                                                set: { effects.lines = GlyphLines(strength: $0) }))
                    GlowSlider(value: $glow)
                    Button {
                        open.toggle()
                    } label: {
                        Label("Change status", systemImage: "arrow.left.arrow.right")
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(LabStyle.base)
                            .background(LabStyle.accent, in: Capsule())
                    }
                    .accessibilityIdentifier("pilot.toggle")
                    Text(reduced ? "Reduce Motion · Instant" : "All tabs · Text lines and Metal outline effects")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: wide ? .infinity : 490)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                .padding(.horizontal, 19)
            }
        }
    }

    private func display<Content: View>(_ title: String, symbol: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold))
            content()
                .aspectRatio(360 / 174, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.16)))
                .accessibilityLabel(title + (open ? ", active" : ", standby"))
                .accessibilityIdentifier("pilot." + title)
        }
    }
}
