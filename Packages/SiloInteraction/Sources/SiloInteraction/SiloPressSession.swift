import Foundation

/// Transient feedback for one contact. Activation remains a separate native action.
public struct SiloPressSession: Sendable {
    public private(set) var pressedID: String?

    public init() {}

    /// Call once on touch-down. An interrupted viewport consumes this contact.
    public mutating func began(at point: CGPoint, in map: SiloInteractionMap,
                               deceleratingID: String? = nil) -> SiloEvent? {
        guard pressedID == nil,
              let target = map.hitTest(point, for: .control, stoppingAt: deceleratingID) else { return nil }
        switch target.role {
        case .scroll:
            return .interruptScroll(id: target.id)
        case .button:
            pressedID = target.id
            return .pressChanged(id: target.id)
        case .textField:
            return nil
        }
    }

    /// Release on touch-up, cancellation or drag recognition. Repeated releases are harmless.
    public mutating func end() -> SiloEvent? {
        guard pressedID != nil else { return nil }
        pressedID = nil
        return .pressChanged(id: nil)
    }

    /// Release once if the button disappears or loses its role during the contact.
    public mutating func reconcile(in map: SiloInteractionMap) -> SiloEvent? {
        guard let pressedID, map.activation(of: pressedID) == nil else { return nil }
        return end()
    }
}
