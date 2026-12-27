import CitizenRecordFeature
import JudicialFeature
import SiloComponents
import SiloInteraction
import SiloSwiftUI
import SiloZeroKit
import SwiftUI

struct JudicialPage: View {
    @Environment(\.siloEffects) private var effects
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var interaction: JudicialInteraction
    @State private var scrollLink: CADisplayLink?
    @FocusState private var focus: String?

    private var allowsInertia: Bool { !reduceMotion && effects.mode != .instant && scenePhase == .active }
    private var directory: Directory { interaction.directory }
    #if DEBUG
    @State private var profile: ProfileRun?
    private let profileName = UserDefaults.standard.string(forKey: "siloProfile")
    #endif

    private var probe: MetalProbe? {
        #if DEBUG
        profile?.probe
        #else
        nil
        #endif
    }

    private var glow: Double {
        #if DEBUG
        if profileName == "judicialNoGlow" { return 0 }
        #endif
        return 0.46
    }

    init(citizens: [CitizenRecord]) {
        _interaction = State(initialValue: JudicialInteraction(citizens: citizens))
    }

    var body: some View {
        GeometryReader { proxy in
            let width = min(max(proxy.size.width - 30, 1), 600)
            let layout = JudicialScene(directory: directory, log: interaction.log, focus: interaction.focusedID,
                                       portrait: RecordPortrait.mara, width: max(RecordLayout.size.width, width)).layout
            let size = layout.scene.size
            let scale = width / size.width
            ScrollView {
                surface(layout)
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: width, height: size.height * scale, alignment: .topLeading)
                    .frame(maxWidth: .infinity, minHeight: max(0, proxy.size.height - 16), alignment: .top)
                    .padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: size) { interaction.stopScrolling() }
        }
        .onChange(of: interaction.deceleration) { updateScrollLink() }
        .onChange(of: allowsInertia) { if !allowsInertia { interaction.stopScrolling() } }
        .onDisappear {
            interaction.stopScrolling()
            scrollLink?.invalidate()
            scrollLink = nil
        }
        #if DEBUG
        .onAppear {
            guard let name = profileName,
                  ["judicial", "judicialNoGlow"].contains(name), profile == nil else { return }
            let run = ProfileRun()
            profile = run
            run.start(name: name) { [state = $interaction.directory] fraction in
                let limit = state.wrappedValue.limit
                state.wrappedValue.move(to: limit * fraction)
            }
        }
        // Separate readback run so screenshots cannot perturb the scroll benchmark.
        .task {
            guard profileName == "judicialBeam", let person = directory.matches.first else { return }
            let run = ProfileRun()
            profile = run
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            interaction.directory.open(number: person.number)
            try? await Task.sleep(for: .milliseconds(185))
            guard !Task.isCancelled else { return }
            run.capturePNG("judicialBeam.png")
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            run.capturePNG("judicialSettled.png")
        }
        .onDisappear { profile?.stop(); profile = nil }
        #endif
    }

    private func updateScrollLink() {
        scrollLink?.invalidate()
        scrollLink = nil
        guard interaction.deceleration != nil else { return }
        let clock = ScrollClock { [state = $interaction] elapsed in
            state.wrappedValue.advanceScroll(elapsed: elapsed)
        }
        let link = CADisplayLink(target: clock, selector: #selector(ScrollClock.tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        scrollLink = link
    }

    private var traceScope: String {
        switch directory.page {
        case .results: "registry"
        case .keypad: "keypad"
        case .detail: "dossier"
        }
    }

    private var shortcuts: [KeyEquivalent: String] {
        guard case .keypad = directory.page else { return [:] }
        return Dictionary(uniqueKeysWithValues: "0123456789".map { (KeyEquivalent($0), "key.\($0)") })
    }

    private func surface(_ layout: SiloLayout) -> some View {
        ZStack(alignment: .topLeading) {
            SiloMetalSurface(scene: layout.scene(focusedOn: interaction.focusedID, pressed: interaction.pressedID),
                             glow: glow, typography: .condensed,
                             motion: effects.mode, lines: effects.lines, traceScope: traceScope, probe: probe)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            SiloInteractionLayer(
                targets: layout.targets, focus: $focus, identifierPrefix: "judicial.", submitLabel: .search,
                text: { _ in directory.query }, scrollValue: interaction.scrollValue,
                deceleratingID: interaction.deceleration?.id, shortcuts: shortcuts,
                handleEvent: { interaction.handle($0, allowsInertia: allowsInertia) }
            )
            .focusEffectDisabled()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(screenLabel)
        .accessibilityIdentifier("judicial")
    }

    private var screenLabel: String {
        switch directory.page {
        case .results: "Citizen registry, \(directory.matches.count) results"
        case .keypad:
            (directory.rejected ? "Invalid code, try again. " : "") +
                "Restricted access. Demo code \(Directory.demoCode), \(directory.digits.count) digits entered"
        case let .detail(person):
            "\(person.givenName) \(person.familyName), \(person.occupation), level \(person.level), file \(person.number)"
        }
    }
}

/// The display link retains this target only for the duration of a flick.
@MainActor
private final class ScrollClock {
    private let start = CACurrentMediaTime()
    private let update: (TimeInterval) -> Void

    init(update: @escaping (TimeInterval) -> Void) {
        self.update = update
    }

    @objc func tick(_ link: CADisplayLink) {
        update(link.targetTimestamp - start)
    }
}
