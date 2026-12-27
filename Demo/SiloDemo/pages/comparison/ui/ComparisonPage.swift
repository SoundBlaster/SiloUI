import MessagePreviewFeature
import SwiftUI

struct ComparisonPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: ComparisonModel
    @State private var metal = true

    init(message: PreviewMessage) {
        _model = State(initialValue: ComparisonModel(message: message))
    }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 650
            let compact = wide && proxy.size.height < 500
            let padding: CGFloat = compact ? 10 : 20
            ScrollView {
                VStack(spacing: compact ? 10 : 21) {
                    Picker("Renderer", selection: $metal) {
                        Text("Canvas").tag(false)
                        Text("ZeroKit").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("mail.renderer")
                    TimelineView(.animation(paused: !model.running)) { tick in
                        MessageComparison(
                            frame: model.preview.frame, glow: model.glow,
                            sideBySide: wide, metal: metal, instant: model.instant, action: model.togglePanel
                        )
                        .onChange(of: tick.date) { model.tick() }
                    }
                    PlaybackControls(model: model, compact: compact)
                }
                .frame(maxWidth: wide ? .infinity : 490)
                .frame(maxWidth: .infinity, minHeight: max(0, proxy.size.height - 2 * padding))
                .padding(.horizontal, 19)
                .padding(.vertical, padding)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onChange(of: reduceMotion, initial: true) { model.setInstant(reduceMotion) }
        .onDisappear { model.pause() }
        .onChange(of: scenePhase) {
            if scenePhase != .active { model.pause() }
        }
    }
}
