import MessagePreviewFeature
import SwiftUI

struct PlaybackControls: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable var model: ComparisonModel
    let compact: Bool

    var body: some View {
        let layout = compact
            ? AnyLayout(HStackLayout(spacing: 22))
            : AnyLayout(VStackLayout(spacing: 17))
        layout {
            VStack(spacing: 4) {
                HStack {
                    Text("Transition")
                    Text(String(format: "%.2f s", model.preview.progress * MessagePreview.duration))
                        .font(.system(.subheadline, design: .monospaced))
                        .foregroundStyle(LabStyle.accent)
                        .accessibilityIdentifier("timestamp")
                    Spacer()
                    Toggle("Instant", isOn: Binding(get: { model.instant }, set: { model.setInstant($0) }))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .disabled(reduceMotion)
                        .accessibilityIdentifier("instant")
                }
                .font(.subheadline.weight(.semibold))
                Slider(value: Binding(get: { model.preview.progress }, set: { model.seek(to: $0) }))
                    .accessibilityLabel("Transition")
                    .accessibilityIdentifier("timeline")
                HStack(spacing: 0) {
                    phase("Header", at: 0)
                    Spacer()
                    phase("Panel", at: MessagePreview.panelStop)
                    Spacer()
                    phase("Message", at: 1)
                }
                .padding(.top, -3)
            }
            VStack(spacing: compact ? 7 : 17) {
                GlowSlider(value: $model.glow)
                HStack(spacing: 10) {
                    if !model.instant {
                        Button(action: model.playOrPause) {
                            Label(
                                model.running ? "Pause" : (model.preview.progress == 1 ? "Replay" : "Play"),
                                systemImage: model.running ? "pause.fill" :
                                    (model.preview.progress == 1 ? "arrow.counterclockwise" : "play.fill")
                            )
                            .frame(maxWidth: .infinity, minHeight: 49)
                            .foregroundStyle(LabStyle.base)
                            .background(LabStyle.accent, in: Capsule())
                        }
                        .accessibilityIdentifier("playback")
                    }
                    Button(action: model.togglePanel) {
                        Label(model.willClose ? "Close" : "Open",
                              systemImage: model.willClose ? "chevron.up" : "chevron.down")
                            .frame(maxWidth: .infinity, minHeight: 49)
                            .foregroundStyle(model.instant ? LabStyle.base : .white)
                            .background(model.instant ? LabStyle.accent : LabStyle.control, in: Capsule())
                    }
                    .accessibilityIdentifier("togglePanel")
                }
                .buttonStyle(.plain)
                .font(.body.weight(.semibold))
            }
        }
    }

    private func phase(_ title: String, at stop: Double) -> some View {
        Button { model.seek(to: stop) } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(abs(model.preview.progress - stop) < 0.01 ? LabStyle.accent : LabStyle.dim)
                .frame(minWidth: 52, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("phase." + title)
    }
}
