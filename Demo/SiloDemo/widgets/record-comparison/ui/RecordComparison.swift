import CitizenRecordFeature
import SiloSwiftUI
import SwiftUI

struct RecordComparison: View {
    let record: CitizenRecord
    let scroll: RecordScroll
    let glow: Double
    let sideBySide: Bool
    let metal: Bool
    let replay: Int
    let move: (Double) -> Void

    var body: some View {
        let layout = RecordLayout(scroll: scroll)
        let stack = sideBySide
            ? AnyLayout(HStackLayout(spacing: 18))
            : AnyLayout(VStackLayout(spacing: 15))
        stack {
            VStack(spacing: 7) {
                DisplayLabel(title: "SwiftUI", renderer: "Native", symbol: "swift", tint: .orange)
                viewport("Native", layout: layout) {
                    NativeRecord(record: record, layout: layout)
                }
            }
            VStack(spacing: 7) {
                DisplayLabel(title: "SiloUI", renderer: metal ? "Metal" : "Canvas", symbol: "waveform.path", tint: LabStyle.accent)
                viewport(metal ? "Metal" : "Canvas", layout: layout) {
                    VectorRecord(record: record, layout: layout, glow: glow, metal: metal, replay: replay)
                }
            }
        }
    }

    private func viewport<Content: View>(
        _ renderer: String, layout: RecordLayout, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        let size = RecordLayout.size
        let details = scroll.visible.map { record.log[$0].date + ", " + record.log[$0].note }
        return Color.clear
            .aspectRatio(size.width / size.height, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let scale = proxy.size.width / size.width
                    content()
                        .scaleEffect(scale, anchor: .topLeading)
                        .allowsHitTesting(false)
                    LogDragArea(layout: layout, scale: scale, move: move)
                }
            }
            .modifier(RecordViewportStyle(native: renderer == "Native"))
            .contentShape(.accessibility, Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(([renderer, record.givenName + " " + record.familyName,
                                  record.occupation, "Level \(record.level)"] + details).joined(separator: ", "))
            .accessibilityValue(layout.rangeLabel)
            .accessibilityIdentifier("record." + renderer)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: move(scroll.position.rounded() + 1)
                case .decrement: move(scroll.position.rounded() - 1)
                @unknown default: break
                }
            }
    }
}

private struct RecordViewportStyle: ViewModifier {
    let native: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if native {
            let border = RoundedRectangle(cornerRadius: 16)
            content
                .clipShape(border)
                .overlay(border.strokeBorder(Color.white.opacity(0.12), lineWidth: 1).allowsHitTesting(false))
        } else {
            content
        }
    }
}

private struct LogDragArea: View {
    let layout: RecordLayout
    let scale: CGFloat
    let move: (Double) -> Void
    @State private var origin: Double?

    private func position(for drag: DragGesture.Value) -> Double {
        let track = drag.startLocation.x > (RecordLayout.entries.width - 26) * scale
        return layout.draggedPosition(from: origin ?? layout.scroll.position,
                                      translation: drag.translation.height / scale, track: track)
    }

    var body: some View {
        let area = RecordLayout.entries
        Color.clear
            .frame(width: area.width * scale, height: area.height * scale)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { drag in
                        if origin == nil { origin = layout.scroll.position }
                        move(position(for: drag))
                    }
                    .onEnded { drag in
                        move(position(for: drag).rounded())
                        origin = nil
                    }
            )
            .siloPointerScroll { phase, _, translation in
                if phase == .began { origin = layout.scroll.position }
                guard let origin else { return }
                let row = layout.draggedPosition(from: origin, translation: translation.height / scale, track: false)
                switch phase {
                case .began, .changed: move(row)
                case .ended: move(row.rounded())
                case .cancelled: move(layout.scroll.position.rounded())
                }
                if phase == .ended || phase == .cancelled { self.origin = nil }
            }
            .offset(y: area.minY * scale)
    }
}
