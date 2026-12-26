import MessagePreviewFeature
import SiloCanvas
import SiloZeroKit
import SwiftUI

struct MessageComparison: View {
    @Environment(\.siloEffects) private var effects
    let frame: PreviewFrame
    let glow: Double
    let sideBySide: Bool
    let metal: Bool
    let instant: Bool
    let action: () -> Void

    var body: some View {
        let stack = sideBySide
            ? AnyLayout(HStackLayout(spacing: 18))
            : AnyLayout(VStackLayout(spacing: 18))
        stack {
            display("SwiftUI", renderer: "Native", symbol: "swift", tint: .orange) {
                GeometryReader { proxy in
                    let viewport = PanelGeometry.viewport
                    NativePreview(frame: frame)
                        .scaleEffect(proxy.size.width / viewport.width, anchor: .topLeading)
                }
            }
            display("SiloUI", renderer: metal ? "Metal" : "Canvas", symbol: "waveform.path", tint: LabStyle.accent) {
                if metal {
                    SiloMetalSurface(scene: MessageScene.make(frame), glow: glow,
                                     motion: !instant && (frame.progress == 0 || frame.progress == 1)
                                         ? effects.mode : .instant, lines: effects.lines)
                        .allowsHitTesting(false)
                } else {
                    SiloSurface(scene: MessageScene.make(frame), glow: glow, lines: effects.lines)
                }
            }
        }
    }

    private func display<Content: View>(
        _ title: String, renderer: String, symbol: String, tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let detail = frame.card > 0 ? frame.message.sender + ", " + frame.message.subject : "1 new message"
        let ratio = PanelGeometry.viewport.width / PanelGeometry.viewport.height
        let border = RoundedRectangle(cornerRadius: 17)
        return VStack(spacing: 9) {
            DisplayLabel(title: title, renderer: renderer, symbol: symbol, tint: tint)
            Button(action: action) {
                Color.clear
                    .aspectRatio(ratio, contentMode: .fit)
                    .overlay { content() }
                    .clipShape(border)
                    .overlay(border.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("preview." + renderer)
            .accessibilityLabel(title + ", " + detail)
            .accessibilityValue(frame.progress.formatted(.percent.precision(.fractionLength(0))))
            .accessibilityHint("Open or close both previews")
        }
    }
}
