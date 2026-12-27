import CitizenRecordFeature
import JudicialFeature
import SiloComponents
import SiloZeroKit
import SwiftUI

struct JudicialPage: View {
    @Environment(\.siloEffects) private var effects
    @State private var directory: Directory
    @State private var log = RecordScroll(count: 0)
    @State private var dragOrigin: Double?
    @FocusState private var editing: Bool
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
        _directory = State(initialValue: Directory(citizens: citizens))
    }

    var body: some View {
        GeometryReader { proxy in
            let width = min(max(proxy.size.width - 30, 1), 600)
            let layout = JudicialScene(directory: directory, log: log, editing: editing,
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
        }
        #if DEBUG
        .onAppear {
            guard let name = profileName,
                  ["judicial", "judicialNoGlow"].contains(name), profile == nil else { return }
            let run = ProfileRun()
            profile = run
            run.start(name: name) { [state = $directory] fraction in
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
            directory.open(number: person.number)
            try? await Task.sleep(for: .milliseconds(185))
            guard !Task.isCancelled else { return }
            run.capturePNG("judicialBeam.png")
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            run.capturePNG("judicialSettled.png")
        }
        .onDisappear { profile?.stop(); profile = nil }
        #endif
        .onDisappear { editing = false }
    }

    private var traceScope: String {
        switch directory.page {
        case .results: "registry"
        case .keypad: "keypad"
        case .detail: "dossier"
        }
    }

    private func surface(_ layout: SiloLayout) -> some View {
        ZStack(alignment: .topLeading) {
            SiloMetalSurface(scene: layout.scene, glow: glow, typography: .condensed,
                             motion: effects.mode, lines: effects.lines, traceScope: traceScope, probe: probe)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ForEach(layout.targets) { target in
                control(target)
                    .frame(width: target.frame.width, height: target.frame.height)
                    .offset(x: target.frame.minX, y: target.frame.minY)
            }
        }
        .contentShape(Rectangle())
        .highPriorityGesture(drag(layout))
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

    @ViewBuilder private func control(_ target: SiloLayout.Target) -> some View {
        switch target.role {
        case .textField:
            // The system supplies editing, keyboard and accessibility. Metal draws the value.
            TextField("", text: Binding(get: { directory.query }, set: { directory.search($0) }))
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .keyboardType(.default)
                .submitLabel(.search)
                .foregroundStyle(.clear)
                .tint(.clear)
                .focused($editing)
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .onSubmit { editing = false }
                .onChange(of: editing) { if editing { directory.dismissMenu() } }
                .accessibilityLabel(target.label)
                .accessibilityIdentifier("judicial." + target.id)
        case .button:
            Button { activate(target.id) } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("judicial." + target.id)
            .accessibilityLabel(target.label)
        case .scroll:
            Color.clear
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityIdentifier("judicial." + target.id)
                .accessibilityLabel(target.label)
                .accessibilityValue(target.id == "log" ? RecordLayout(scroll: log).rangeLabel :
                    "\(directory.visible.lowerBound + 1)–\(directory.visible.upperBound) / \(directory.matches.count)")
                .accessibilityAdjustableAction { direction in
                    let step = direction == .increment ? 1 : -1
                    if target.id == "log" { log.step(step) }
                    else { directory.move(to: directory.position + Double(step)) }
                }
        }
    }

    private func drag(_ layout: SiloLayout) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard let target = layout.targets.first(where: {
                    $0.role == .scroll && $0.frame.contains(value.startLocation)
                }) else { return }
                let track = value.startLocation.x > target.frame.maxX - 20
                if target.id == "log" {
                    if dragOrigin == nil { dragOrigin = log.position }
                    let next = RecordLayout(scroll: log).draggedPosition(from: dragOrigin ?? 0,
                                                                         translation: value.translation.height,
                                                                         track: track)
                    log.move(to: next)
                } else {
                    if dragOrigin == nil { dragOrigin = directory.position }
                    let delta = track ? value.translation.height * Double(directory.matches.count) / target.frame.height
                                      : -value.translation.height / JudicialScene.rowHeight
                    directory.move(to: (dragOrigin ?? 0) + delta)
                }
            }
            .onEnded { _ in
                dragOrigin = nil
                log.move(to: log.position.rounded())
                directory.move(to: directory.position.rounded())
            }
    }

    private func activate(_ id: String) {
        if id == "find" { editing = true; return }
        editing = false
        switch id {
        case "levels": directory.toggle(.band)
        case "order": directory.toggle(.order)
        case "dismiss": directory.dismissMenu()
        case "clear": directory.search("")
        case "reset": directory.clear()
        case "next", "previous":
            let step = Double(directory.capacity)
            directory.move(to: directory.position + (id == "next" ? step : -step))
        case "back", "close": directory.back()
        case "clearCode": directory.resetEntry()
        case "erase": directory.erase()
        case "logUp": log.step(-1)
        case "logDown": log.step(1)
        default:
            let parts = id.split(separator: ".")
            guard parts.count == 2 else { return }
            if parts[0] == "file" {
                directory.open(number: String(parts[1]))
            } else if let n = Int(parts[1]) {
                if parts[0] == "key" {
                    directory.enter(n)
                    if case let .detail(person) = directory.page { log = RecordScroll(count: person.log.count) }
                } else if parts[0] == "option" {
                    if directory.menu == .band, Directory.Band.allCases.indices.contains(n) {
                        directory.filter(Directory.Band.allCases[n])
                    } else if directory.menu == .order, Directory.Order.allCases.indices.contains(n) {
                        directory.sort(Directory.Order.allCases[n])
                    }
                }
            }
        }
    }
}
