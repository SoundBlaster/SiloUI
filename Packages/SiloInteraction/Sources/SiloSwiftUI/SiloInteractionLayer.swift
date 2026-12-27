import SiloComponents
import SiloInteraction
import SwiftUI

/// Native input and accessibility for a Silo layout. Overlay it at the scene's logical size
/// and transform the completed surface as a unit.
public struct SiloInteractionLayer: View {
    private let map: SiloInteractionMap
    private let focus: FocusState<String?>.Binding
    private let identifierPrefix: String
    private let submitLabel: SubmitLabel
    private let text: (String) -> String
    private let scrollValue: (String) -> String
    private let onEvent: (SiloEvent) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var drag = SiloDragSession()
    @GestureState private var recognizingDrag = false

    public init(targets: [SiloLayout.Target], focus: FocusState<String?>.Binding,
                identifierPrefix: String = "", submitLabel: SubmitLabel = .done,
                text: @escaping (String) -> String = { _ in "" },
                scrollValue: @escaping (String) -> String = { _ in "" },
                onEvent: @escaping (SiloEvent) -> Void) {
        self.map = SiloInteractionMap(targets: targets)
        self.focus = focus
        self.identifierPrefix = identifierPrefix
        self.submitLabel = submitLabel
        self.text = text
        self.scrollValue = scrollValue
        self.onEvent = onEvent
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(map.targets) { target in
                control(target)
                    .frame(width: target.frame.width, height: target.frame.height)
                    .offset(x: target.frame.minX, y: target.frame.minY)
                    .accessibilityIdentifier(identifierPrefix + target.id)
                    .accessibilityLabel(target.label)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .highPriorityGesture(scrollGesture, including: map.targets.contains { $0.role == .scroll } ? .all : .subviews)
        .onChange(of: focus.wrappedValue) { _, id in
            if let event = map.focusChange(to: id) { onEvent(event) }
            else { focus.wrappedValue = nil }
        }
        .onChange(of: map.targets, initial: true) {
            if let id = focus.wrappedValue, map.focusChange(to: id) == nil { focus.wrappedValue = nil }
            send(drag.reconcile(in: map))
        }
        // SwiftUI resets GestureState on cancellation, even when onEnded is skipped.
        .onChange(of: recognizingDrag) { if !recognizingDrag { send(drag.cancel()) } }
        .onChange(of: scenePhase) { if scenePhase != .active { send(drag.cancel()) } }
        .onDisappear {
            send(drag.cancel())
            focus.wrappedValue = nil
        }
    }

    @ViewBuilder
    private func control(_ target: SiloLayout.Target) -> some View {
        let id = target.id
        switch target.role {
        case .button:
            Button { send(map.activation(of: id)) } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        case .textField:
            TextField("", text: Binding(get: { text(id) }, set: { send(map.textChange($0, in: id)) }))
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .submitLabel(submitLabel)
                .foregroundStyle(.clear)
                .tint(.clear)
                .focused(focus, equals: id)
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .onSubmit { send(map.submission(of: id)) }
        case .scroll:
            Color.clear
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityValue(scrollValue(id))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: send(map.adjustment(.increment, of: id))
                    case .decrement: send(map.adjustment(.decrement, of: id))
                    @unknown default: break
                    }
                }
        }
    }

    private var scrollGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .updating($recognizingDrag) { _, active, _ in active = true }
            .onChanged { value in
                send(drag.changed(from: value.startLocation, translation: value.translation, in: map))
            }
            .onEnded { value in
                send(drag.ended(translation: value.translation, in: map))
            }
    }

    private func send(_ event: SiloEvent?) {
        if let event { onEvent(event) }
    }
}
