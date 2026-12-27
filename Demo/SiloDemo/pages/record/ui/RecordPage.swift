import CitizenRecordFeature
import SwiftUI

struct RecordPage: View {
    @Environment(\.scenePhase) private var phase
    @State private var scroll: RecordScroll
    @State private var playing = false
    @State private var replayCount = 0
    @State private var glow = 0.6
    @State private var metal = true
    let record: CitizenRecord

    init(record: CitizenRecord) {
        self.record = record
        _scroll = State(initialValue: RecordScroll(count: record.log.count))
    }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 650
            let compact = wide && proxy.size.height < 500
            let inset: CGFloat = compact ? 6 : 12
            let widthLimit: CGFloat = compact
                ? max(400, (proxy.size.height - 135) * (360.0 / 234.0) * 2 + 18)
                : (wide ? .infinity : 480)
            let width = min(proxy.size.width - 38, widthLimit)
            ScrollView {
                VStack(spacing: compact ? 10 : 18) {
                    Picker("Renderer", selection: $metal) {
                        Text("Canvas").tag(false)
                        Text("ZeroKit").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("record.renderer")
                    RecordComparison(
                        record: record, scroll: scroll, glow: glow,
                        sideBySide: wide, metal: metal, replay: replayCount, move: move
                    )
                    controls(compact: compact)
                }
                .frame(width: max(0, width))
                .frame(maxWidth: .infinity, minHeight: max(0, proxy.size.height - 2 * inset))
                .padding(.vertical, inset)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onDisappear { playing = false }
        .onChange(of: phase) {
            if phase != .active { playing = false }
        }
        .task(id: playing) {
            if playing { await replay() }
        }
    }

    private func controls(compact: Bool) -> some View {
        let layout = compact
            ? AnyLayout(HStackLayout(spacing: 22))
            : AnyLayout(VStackLayout(spacing: 10))
        return layout {
            HStack(spacing: 12) {
                HStack(spacing: 7) {
                    Text("Rows").font(.subheadline.weight(.medium))
                    Picker("Rows", selection: Binding(get: { scroll.density }, set: { density in
                        playing = false
                        scroll.setDensity(density)
                    })) {
                        ForEach(RecordScroll.Density.allCases, id: \.self) { density in
                            Text(String(density.rawValue)).tag(density)
                        }
                    }
                    .frame(width: 88)
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("rows")
                }
                GlowSlider(value: $glow)
            }
            HStack(spacing: 10) {
                Button {
                    playing.toggle()
                    if playing {
                        replayCount += 1
                        scroll.move(to: 0)
                    }
                } label: {
                    Label(playing ? "Stop" : "Replay", systemImage: playing ? "stop.fill" : "arrow.counterclockwise")
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(LabStyle.base)
                        .background(LabStyle.accent, in: Capsule())
                }
                .accessibilityIdentifier("record.replay")
                stepButton(-1)
                stepButton(1)
            }
            .buttonStyle(.plain)
            .font(.body.weight(.semibold))
        }
    }

    private func stepButton(_ delta: Int) -> some View {
        let up = delta < 0
        let atEnd = up ? scroll.position <= 0 : scroll.position >= scroll.limit
        return Button {
            playing = false
            scroll.step(delta)
        } label: {
            Image(systemName: up ? "chevron.up" : "chevron.down")
                .frame(width: 66, height: 48)
                .foregroundStyle(.white.opacity(atEnd ? 0.3 : 1))
                .background(LabStyle.control, in: Capsule())
        }
        .disabled(atEnd)
        .keyboardShortcut(up ? .upArrow : .downArrow, modifiers: [])
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(up ? "Previous entry" : "Next entry")
        .accessibilityIdentifier(up ? "record.previous" : "record.next")
    }

    private func move(to row: Double) {
        playing = false
        scroll.move(to: row)
    }

    // First visible changes in clip 11. The fifth step of the burst is estimated.
    private func replay() async {
        let clock = ContinuousClock()
        let start = clock.now
        let milliseconds = [103, 603, 720, 853, 970, 1078, 1187, 1720, 2220, 2353]
        for time in milliseconds {
            do {
                try await clock.sleep(until: start.advanced(by: .milliseconds(time)))
            } catch { return }
            guard playing, !Task.isCancelled else { return }
            scroll.step(1)
        }
        playing = false
    }
}
