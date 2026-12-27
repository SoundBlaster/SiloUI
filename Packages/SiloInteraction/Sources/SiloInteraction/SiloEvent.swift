import Foundation

/// A semantic change or command addressed to a stable layout identifier.
public enum SiloEvent: Equatable, Sendable {
    public enum Adjustment: Sendable { case increment, decrement }

    case activate(id: String)
    /// Reports actual text input focus. Nil means that no field is focused.
    case focusChanged(id: String?)
    case textChanged(id: String, value: String)
    case submit(id: String)
    case adjust(id: String, direction: Adjustment)
    case drag(id: String, value: SiloDrag)
}

/// One update of a captured viewport drag, in logical scene points.
public struct SiloDrag: Equatable, Sendable {
    public enum Phase: Sendable { case began, changed, ended, cancelled }

    public let phase: Phase
    public let frame: CGRect
    public let start: CGPoint
    /// Total displacement from the same starting point, including on the first sample.
    public let translation: CGSize
}
