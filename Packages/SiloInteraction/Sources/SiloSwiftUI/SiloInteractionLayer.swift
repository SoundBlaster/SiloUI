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
    private let deceleratingID: String?
    private let shortcuts: [KeyEquivalent: String]
    private let handleEvent: (SiloEvent) -> SiloEventResult

    @Environment(\.scenePhase) private var scenePhase
    @State private var drag = SiloDragSession()
    @State private var pointerScroll = SiloDragSession(source: .indirectScroll)
    @GestureState private var recognizingDrag = false
    @State private var pendingFocus: String?
    @State private var keyboardVisible = false
    @State private var press = SiloPressSession()
    @GestureState private var contact = Contact.idle
    private static let dragDistance: CGFloat = 6

    private enum Contact: Equatable {
        case idle, down(CGPoint), moved
    }

    public init(targets: [SiloLayout.Target], focus: FocusState<String?>.Binding,
                identifierPrefix: String = "", submitLabel: SubmitLabel = .done,
                text: @escaping (String) -> String = { _ in "" },
                scrollValue: @escaping (String) -> String = { _ in "" },
                deceleratingID: String? = nil,
                onEvent: @escaping (SiloEvent) -> Void) {
        self.init(targets: targets, focus: focus, identifierPrefix: identifierPrefix, submitLabel: submitLabel,
                  text: text, scrollValue: scrollValue, deceleratingID: deceleratingID, handleEvent: { event in
                      onEvent(event)
                      return .none
                  })
    }

    /// Return a focus request when an action changes the set of controls, for example on menu dismissal.
    /// Shortcuts activate visible buttons only while the surface has focus outside a text editor.
    /// Pass the moving viewport's ID to consume the touch that stops it, leaving other controls active.
    public init(targets: [SiloLayout.Target], focus: FocusState<String?>.Binding,
                identifierPrefix: String = "", submitLabel: SubmitLabel = .done,
                text: @escaping (String) -> String = { _ in "" },
                scrollValue: @escaping (String) -> String = { _ in "" },
                deceleratingID: String? = nil,
                shortcuts: [KeyEquivalent: String] = [:],
                handleEvent: @escaping (SiloEvent) -> SiloEventResult) {
        self.map = SiloInteractionMap(targets: targets)
        self.focus = focus
        self.identifierPrefix = identifierPrefix
        self.submitLabel = submitLabel
        self.text = text
        self.scrollValue = scrollValue
        self.deceleratingID = deceleratingID
        self.shortcuts = shortcuts
        self.handleEvent = handleEvent
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(map.targets) { target in
                control(target)
                    .frame(width: target.frame.width, height: target.frame.height)
                    .accessibilityIdentifier(identifierPrefix + target.id)
                    .accessibilityLabel(target.label)
                    .overlay {
                        // Scroll targets follow their children in layout order. Keep the
                        // touch catcher outside the native control's accessibility modifiers.
                        if target.role == .scroll, target.id == deceleratingID {
                            Color.clear.contentShape(Rectangle()).accessibilityHidden(true)
                        }
                    }
                    .offset(x: target.frame.minX, y: target.frame.minY)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .highPriorityGesture(scrollGesture, including: map.targets.contains { $0.role == .scroll } ? .all : .subviews)
        .simultaneousGesture(contactGesture)
        .onChange(of: contact) {
            if case .down(let point) = contact {
                send(press.began(at: point, in: map, deceleratingID: deceleratingID))
            } else { send(press.end()) }
        }
        .onKeyPress(keys: Set([.tab, .return, .space, .upArrow, .downArrow]).union(shortcuts.keys),
                    phases: .down, action: handleKey)
        #if os(iOS)
        .siloPointerScroll(accepts: { map.hitTest($0, for: .scroll) != nil }) { phase, start, translation in
            switch phase {
            case .began, .changed:
                send(pointerScroll.changed(from: start, translation: translation, in: map))
            case .ended:
                send(pointerScroll.ended(translation: translation, in: map))
            case .cancelled:
                send(pointerScroll.cancel())
            }
        }
        // Designed for iPad can insert a literal Tab before onKeyPress runs.
        // Bind the shortcut only while this editor has a destination inside the surface.
        .background {
            if ProcessInfo.processInfo.isiOSAppOnMac,
               let id = focus.wrappedValue, map.targets.contains(where: { $0.id == id && $0.role == .textField }),
               let next = map.focusTarget(from: id, moving: .forward) {
                Button(action: { transferFocus(to: next.id) }) { EmptyView() }
                    .keyboardShortcut(.tab, modifiers: [])
                    .accessibilityHidden(true)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardVisible = true
        }
        // iPadOS can dismiss the accessory bar and keyboard separately. A second
        // willHide after didHide means the editor is still resigning focus.
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
            keyboardVisible = false
            guard focus.wrappedValue == nil, let next = pendingFocus else { return }
            pendingFocus = nil
            if scenePhase == .active, map.focusChange(to: next) != nil { focus.wrappedValue = next }
            else { send(.focusChanged(id: nil)) }
        }
        #endif
        .onChange(of: focus.wrappedValue) { previous, id in
            // iPadOS can reset focus during keyboard dismissal. Complete this transfer
            // once the keyboard leaves, keeping the next target in the layout.
            if id == nil, pendingFocus != nil, keyboardVisible,
               map.targets.contains(where: { $0.id == previous && $0.role == .textField }) { return }
            let next = pendingFocus
            pendingFocus = nil
            if id == nil, let next, map.focusChange(to: next) != nil {
                focus.wrappedValue = next
                return
            }
            if let event = map.focusChange(to: id) { send(event) }
            else { focus.wrappedValue = nil }
        }
        .onChange(of: map.targets, initial: true) {
            if let id = focus.wrappedValue, map.focusChange(to: id) == nil { focus.wrappedValue = nil }
            send(press.reconcile(in: map))
            send(drag.reconcile(in: map))
            send(pointerScroll.reconcile(in: map))
        }
        // SwiftUI resets GestureState on cancellation, even when onEnded is skipped.
        .onChange(of: recognizingDrag) { if !recognizingDrag { send(drag.cancel()) } }
        .onChange(of: scenePhase) {
            if scenePhase != .active {
                send(press.end())
                send(drag.cancel())
                send(pointerScroll.cancel())
            }
        }
        .onDisappear {
            pendingFocus = nil
            keyboardVisible = false
            send(press.end())
            send(drag.cancel())
            send(pointerScroll.cancel())
            if focus.wrappedValue != nil { _ = handleEvent(.focusChanged(id: nil)) }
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
            .focusable()
            .focused(focus, equals: id)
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
                .focusable(interactions: .edit)
                .focused(focus, equals: id)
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

    // Observe touch-down alongside the priority scroll recognizer. A ButtonStyle
    // alone receives isPressed too late when SwiftUI waits for that drag to fail.
    private var contactGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($contact) { value, state, _ in
                if state == .idle { state = .down(value.startLocation) }
                if case .down = state, hypot(value.translation.width, value.translation.height) >= Self.dragDistance {
                    state = .moved
                }
            }
    }

    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        let id = focus.wrappedValue
        if press.key == .tab, press.modifiers.subtracting(.shift).isEmpty {
            let direction: SiloInteractionMap.FocusDirection = press.modifiers.contains(.shift) ? .backward : .forward
            guard let target = map.focusTarget(from: id, moving: direction) else { return .ignored }
            if let id, map.targets.contains(where: { $0.id == id && $0.role == .textField }) {
                transferFocus(to: target.id)
            } else { focus.wrappedValue = target.id }
            return .handled
        }
        guard let id, press.modifiers.subtracting(.numericPad).isEmpty,
              map.targets.contains(where: { $0.id == id && $0.role != .textField }) else { return .ignored }
        let event: SiloEvent?
        switch press.key {
        case .return, .space: event = map.activation(of: id)
        case .upArrow: event = map.adjustment(.decrement, of: id)
        case .downArrow: event = map.adjustment(.increment, of: id)
        default: event = shortcuts[press.key].flatMap { map.activation(of: $0) }
        }
        guard let event else { return .ignored }
        send(event)
        return .handled
    }

    private var scrollGesture: some Gesture {
        DragGesture(minimumDistance: Self.dragDistance)
            .updating($recognizingDrag) { _, active, _ in active = true }
            .onChanged { value in
                send(press.end())
                send(drag.changed(from: value.startLocation, translation: value.translation, in: map))
            }
            .onEnded { value in
                send(drag.ended(translation: value.translation, velocity: value.velocity, in: map))
            }
    }

    private func send(_ event: SiloEvent?) {
        if let event, case .focus(let id) = handleEvent(event) { transferFocus(to: id) }
    }

    // Resigning an editor or removing a focused control can overwrite a simultaneous
    // focus assignment. Finish the handoff when SwiftUI reports the resignation.
    private func transferFocus(to id: String?) {
        guard id != focus.wrappedValue else { return }
        if let id, focus.wrappedValue != nil {
            pendingFocus = id
            focus.wrappedValue = nil
        } else {
            pendingFocus = nil
            focus.wrappedValue = id
        }
    }
}
