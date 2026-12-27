import Foundation
import SiloComponents

/// The visible targets for a single layout. No scene, renderer or closures are retained.
public struct SiloInteractionMap: Sendable {
    public enum Intent: Sendable { case control, scroll }
    public enum FocusDirection: Sendable { case forward, backward }

    public let targets: [SiloLayout.Target]
    /// Ambiguous identifiers are excluded from both hit testing and native input.
    public let duplicateIDs: Set<String>

    public init(targets: [SiloLayout.Target]) {
        var seen = Set<String>()
        var duplicates = Set<String>()
        for target in targets where !seen.insert(target.id).inserted { duplicates.insert(target.id) }
        self.duplicateIDs = duplicates
        // SiloLayout appends each viewport after its children. Omit an ambiguous
        // or missing viewport's subtree from both native controls and hit tests.
        var containers = Set<String>()
        self.targets = targets.reversed().filter { target in
            guard !duplicates.contains(target.id) else { return false }
            if let parent = target.scrollContainerID, !containers.contains(parent) { return false }
            if target.role == .scroll { containers.insert(target.id) }
            return true
        }.reversed()
    }

    /// Hit-tests a point after the host has converted it to scene coordinates.
    /// A row handles activation. Its nearest scrolling ancestor handles drags.
    public func hitTest(_ point: CGPoint, for intent: Intent) -> SiloLayout.Target? {
        hitTest(point, for: intent, stoppingAt: nil)
    }

    /// A moving viewport intercepts a touch before any of its descendants, including nested lists.
    func hitTest(_ point: CGPoint, for intent: Intent, stoppingAt viewportID: String?) -> SiloLayout.Target? {
        guard point.x.isFinite, point.y.isFinite else { return nil }
        var viewport: SiloLayout.Target?
        // A viewport is registered after its contents. Descend only into the frontmost subtree.
        for target in targets.reversed() where target.scrollContainerID == viewport?.id && target.frame.contains(point) {
            if target.role == .scroll {
                if target.id == viewportID { return target }
                viewport = target
            } else {
                return intent == .control ? target : viewport
            }
        }
        return intent == .scroll ? viewport : nil
    }

    /// Native controls and coordinate-driven hosts resolve to the same action.
    public func activation(of id: String) -> SiloEvent? {
        contains(id, role: .button) ? .activate(id: id) : nil
    }

    /// Follows layout order. A nil origin enters the surface. A nil result lets the host
    /// continue outside this surface, including when the old target no longer exists.
    public func focusTarget(from id: String?, moving direction: FocusDirection) -> SiloLayout.Target? {
        guard let id else { return direction == .forward ? targets.first : targets.last }
        guard let index = targets.firstIndex(where: { $0.id == id }) else { return nil }
        let next = index + (direction == .forward ? 1 : -1)
        return targets.indices.contains(next) ? targets[next] : nil
    }

    public func focusChange(to id: String?) -> SiloEvent? {
        if let id, !targets.contains(where: { $0.id == id }) { return nil }
        return .focusChanged(id: id)
    }

    public func textChange(_ value: String, in id: String) -> SiloEvent? {
        contains(id, role: .textField) ? .textChanged(id: id, value: value) : nil
    }

    public func submission(of id: String) -> SiloEvent? {
        contains(id, role: .textField) ? .submit(id: id) : nil
    }

    public func adjustment(_ direction: SiloEvent.Adjustment, of id: String) -> SiloEvent? {
        contains(id, role: .scroll) ? .adjust(id: id, direction: direction) : nil
    }

    private func contains(_ id: String, role: SiloLayout.Target.Role) -> Bool {
        targets.contains { $0.id == id && $0.role == role }
    }
}
