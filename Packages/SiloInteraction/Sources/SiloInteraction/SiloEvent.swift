import Foundation

/// A semantic change or command addressed to a stable layout identifier.
public enum SiloEvent: Equatable, Sendable {
    public enum Adjustment: Sendable { case increment, decrement }

    case activate(id: String)
    /// Transient visual feedback only. Nil releases the pressed button without activating it.
    case pressChanged(id: String?)
    /// A touch in a moving viewport consumes the tap and stops deceleration.
    case interruptScroll(id: String)
    /// Reports keyboard focus on a visible target. Nil means focus left the surface.
    case focusChanged(id: String?)
    case textChanged(id: String, value: String)
    case submit(id: String)
    case adjust(id: String, direction: Adjustment)
    case drag(id: String, value: SiloDrag)
}

/// An optional request from the application to its keyboard host.
public enum SiloEventResult: Equatable, Sendable {
    case none
    /// Move to an ID in the resulting layout, or release focus with nil.
    case focus(String?)
}

/// One update of a captured viewport drag, in logical scene points.
public struct SiloDrag: Equatable, Sendable {
    public enum Phase: Sendable { case began, changed, ended, cancelled }
    /// A scroll gesture moves content even when the pointer is over a scrollbar.
    public enum Source: Sendable { case direct, indirectScroll }

    public let phase: Phase
    public let source: Source
    public let frame: CGRect
    public let start: CGPoint
    /// Total displacement from the same starting point, including on the first sample.
    public let translation: CGSize
    /// Release velocity in logical points per second. Zero until a successful end.
    public let velocity: CGSize
}
