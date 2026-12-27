import Foundation
import SiloComponents
import SiloInteraction
import Testing

private func directory(offset: CGFloat = 0, width: CGFloat = 200) -> SiloInteractionMap {
    let layout = SiloLayout(size: CGSize(width: width + 20, height: 160)) {
        SiloPanel(CGRect(x: 10, y: 8, width: width, height: 144)) {
            SiloVStack {
                SiloTextField("Name", id: "query", value: "")
                SiloScrollView("Results", id: "rows", offset: offset) {
                    SiloVStack {
                        for i in 0..<8 {
                            SiloButton("Row", id: "row.\(i)").frame(height: 40)
                        }
                    }
                }
            }
        }
    }
    return SiloInteractionMap(targets: layout.targets)
}

@Test func controlsAndDragShareClippedCoordinates() {
    let map = directory(offset: 60)
    let point = CGPoint(x: 11, y: 55)
    let row = map.hitTest(point, for: .control)
    #expect(row?.id == "row.1")
    #expect(row?.frame == CGRect(x: 10, y: 52, width: 200, height: 20))
    #expect(map.hitTest(point, for: .scroll)?.id == "rows")
    #expect(map.hitTest(CGPoint(x: 11, y: 51), for: .control)?.id == "query")
    #expect(map.hitTest(CGPoint(x: 11, y: 51), for: .scroll) == nil)
    #expect(map.hitTest(CGPoint(x: 9, y: 100), for: .control) == nil)
    #expect(map.hitTest(CGPoint(x: 11, y: 152), for: .scroll) == nil)
    #expect(map.hitTest(CGPoint(x: CGFloat.nan, y: 55), for: .control) == nil)
    #expect(map.activation(of: "row.1") == .activate(id: "row.1"))
    #expect(map.activation(of: "row.0") == nil)
}

@Test func pressingAClippedRowReleasesOnceWhenItDisappears() {
    let map = directory(offset: 60)
    let point = CGPoint(x: 11, y: 55)
    var press = SiloPressSession()
    #expect(press.began(at: CGPoint(x: 11, y: 40), in: map) == nil)
    #expect(press.began(at: point, in: map) == .pressChanged(id: "row.1"))
    #expect(press.pressedID == "row.1")
    #expect(press.reconcile(in: map) == nil)
    #expect(press.reconcile(in: directory(offset: 150)) == .pressChanged(id: nil))
    #expect(press.pressedID == nil)
    #expect(press.end() == nil)
    #expect(press.began(at: point, in: map, deceleratingID: "rows") == .interruptScroll(id: "rows"))
    #expect(press.end() == nil)
    #expect(press.began(at: point, in: map) == .pressChanged(id: "row.1"))
    #expect(press.end() == .pressChanged(id: nil))
}

@Test func fieldAndAccessibilityActionsRequireMatchingRoles() {
    let map = directory()
    #expect(map.focusChange(to: "query") == .focusChanged(id: "query"))
    #expect(map.focusChange(to: nil) == .focusChanged(id: nil))
    #expect(map.textChange("Ж", in: "query") == .textChanged(id: "query", value: "Ж"))
    #expect(map.textChange("", in: "query") == .textChanged(id: "query", value: ""))
    #expect(map.submission(of: "query") == .submit(id: "query"))
    #expect(map.adjustment(.decrement, of: "rows") == .adjust(id: "rows", direction: .decrement))
    #expect(map.adjustment(.increment, of: "row.0") == nil)
    #expect(map.activation(of: "query") == nil)
    #expect(map.focusChange(to: "row.0") == .focusChanged(id: "row.0"))
    #expect(map.focusChange(to: "removed") == nil)
    #expect(map.textChange("text", in: "rows") == nil)
    #expect(map.submission(of: "removed") == nil)
}

@Test func frontmostControlAndInnermostViewportWin() {
    let layout = SiloLayout(size: CGSize(width: 200, height: 150)) {
        SiloScrollView("Outer", id: "outer", height: 300) {
            SiloScrollView("Inner", id: "inner", in: CGRect(x: 10, y: 10, width: 100, height: 90), height: 200) {
                SiloButton("A", id: "a")
                SiloButton("B", id: "b")
            }
        }
        SiloButton("Exit", id: "exit", in: CGRect(x: 30, y: 30, width: 60, height: 44))
    }
    let map = SiloInteractionMap(targets: layout.targets)
    let inside = CGPoint(x: 20, y: 15)
    #expect(map.hitTest(inside, for: .control)?.id == "b")
    #expect(map.hitTest(inside, for: .scroll)?.id == "inner")
    #expect(map.hitTest(CGPoint(x: 110, y: 125), for: .scroll)?.id == "outer")
    let overlay = CGPoint(x: 35, y: 40)
    #expect(map.hitTest(overlay, for: .control)?.id == "exit")
    #expect(map.hitTest(overlay, for: .scroll) == nil)
    var press = SiloPressSession()
    #expect(press.began(at: inside, in: map, deceleratingID: "outer") == .interruptScroll(id: "outer"))
    #expect(press.began(at: inside, in: map, deceleratingID: "inner") == .interruptScroll(id: "inner"))
    #expect(press.began(at: overlay, in: map, deceleratingID: "outer") == .pressChanged(id: "exit"))
}

@Test func duplicateIDsCannotDispatchToEitherControl() {
    let layout = SiloLayout(size: CGSize(width: 200, height: 150)) {
        SiloVStack {
            SiloButton("First", id: "same")
            SiloTextField("Second", id: "same", value: "")
            SiloButton("Third", id: "third")
        }
    }
    let map = SiloInteractionMap(targets: layout.targets)
    #expect(map.duplicateIDs == ["same"])
    #expect(map.targets.map(\.id) == ["third"])
    #expect(map.activation(of: "same") == nil)
    #expect(map.focusChange(to: "same") == nil)
    #expect(map.hitTest(CGPoint(x: 1, y: 1), for: .control) == nil)
}

@Test func ambiguousScrollContainersDisableTheirRowsForAllHosts() {
    let layout = SiloLayout(size: CGSize(width: 200, height: 150)) {
        SiloVStack {
            for id in ["first", "second"] {
                SiloScrollView("Rows", id: "list", height: 300) {
                    SiloButton("Open", id: id)
                }
            }
        }
    }
    let map = SiloInteractionMap(targets: layout.targets)
    #expect(map.duplicateIDs == ["list"])
    #expect(map.targets.isEmpty)
    #expect(map.activation(of: "first") == nil)
    #expect(map.hitTest(CGPoint(x: 15, y: 15), for: .scroll) == nil)
}

@Test(arguments: [SiloDrag.Source.direct, .indirectScroll])
func capturedDragKeepsTheStartAcrossRowRecycling(source: SiloDrag.Source) throws {
    var session = SiloDragSession(source: source)
    let map = directory()
    let start = CGPoint(x: 80, y: 70)
    let first = CGSize(width: 0, height: -7)
    let initial = session.changed(from: start, translation: first, in: map)
    let began = try #require(initial)
    guard case let .drag("rows", sample) = began else {
        Issue.record("Missing captured drag")
        return
    }
    #expect(sample.phase == .began)
    #expect(sample.source == source)
    #expect(sample.translation == first)
    let recycled = directory(offset: 180)
    #expect(session.reconcile(in: recycled) == nil)
    let moved = session.changed(from: start, translation: CGSize(width: 0, height: -180), in: recycled)
    let last = CGSize(width: 0, height: -205)
    let release = CGSize(width: 30, height: -720)
    let end = session.ended(translation: last, velocity: release, in: recycled)
    guard case let .drag("rows", change) = moved, case let .drag("rows", final) = end else {
        Issue.record("Drag did not survive scrolling")
        return
    }
    #expect(change.phase == .changed)
    #expect(change.source == source)
    #expect(change.start == start)
    #expect(final.phase == .ended)
    #expect(final.source == source)
    #expect(final.translation == last)
    #expect(sample.velocity == .zero)
    #expect(change.velocity == .zero)
    #expect(final.velocity == release)
    #expect(session.cancel() == nil)
}

@Test(arguments: [true, false])
func staleDragCancelsExactlyOnce(resized: Bool) throws {
    var session = SiloDragSession()
    let start = CGPoint(x: 20, y: 65)
    let map = directory()
    let replacement = resized ? directory(width: 165) : SiloInteractionMap(targets: [])
    let initial = session.changed(from: start, translation: .zero, in: map)
    _ = try #require(initial)
    guard case let .drag("rows", value) = session.reconcile(in: replacement) else {
        Issue.record("Expected a cancellation")
        return
    }
    #expect(value.phase == .cancelled)
    #expect(value.velocity == .zero)
    #expect(session.reconcile(in: replacement) == nil)
    #expect(session.changed(from: start, translation: .zero, in: map) == nil)
    #expect(session.ended(translation: .zero, in: map) == nil)
    #expect(session.changed(from: start, translation: .zero, in: map) != nil)
    #expect(session.cancel() != nil)
    #expect(session.cancel() == nil)
}

@Test func dragStartingOutsideNeverAcquiresANewViewport() {
    var session = SiloDragSession()
    let map = directory()
    let start = CGPoint(x: 80, y: 65)
    #expect(session.changed(from: start, translation: .zero, in: SiloInteractionMap(targets: [])) == nil)
    #expect(session.changed(from: start, translation: .zero, in: map) == nil)
    #expect(session.ended(translation: .zero, in: map) == nil)
    #expect(session.changed(from: start, translation: .zero, in: map) != nil)
    let invalid = CGSize(width: 0, height: CGFloat.infinity)
    guard case let .drag(_, value) = session.ended(translation: invalid, in: map) else {
        Issue.record("Expected cancellation on non-finite input")
        return
    }
    #expect(value.phase == .cancelled)
    #expect(value.translation == .zero)
}

@Test func focusFollowsVisibleLayoutOrderAndCanLeaveInBothDirections() {
    let map = directory(offset: 60)
    #expect(map.targets.map(\.id) == ["query", "row.1", "row.2", "row.3", "rows"])
    #expect(map.focusTarget(from: nil, moving: .forward)?.id == "query")
    #expect(map.focusTarget(from: nil, moving: .backward)?.id == "rows")
    #expect(map.focusTarget(from: "query", moving: .backward) == nil)
    #expect(map.focusTarget(from: "rows", moving: .forward) == nil)
    #expect(map.focusTarget(from: "query", moving: .forward)?.id == "row.1")
    #expect(map.focusTarget(from: "row.2", moving: .backward)?.id == "row.1")
    #expect(map.focusChange(to: "row.2") == .focusChanged(id: "row.2"))
    #expect(map.focusChange(to: "rows") == .focusChanged(id: "rows"))
    #expect(map.submission(of: "rows") == nil)
    let scrolled = directory(offset: 160)
    #expect(scrolled.focusChange(to: "row.2") == nil)
    #expect(scrolled.focusTarget(from: "row.2", moving: .forward) == nil)
    #expect(SiloInteractionMap(targets: []).focusTarget(from: nil, moving: .backward) == nil)
}

@Test func focusUsesStableIDsRatherThanFrameSorting() {
    let layout = SiloLayout(size: CGSize(width: 250, height: 110)) {
        SiloTextField("Name", id: "name", value: "", in: CGRect(x: 0, y: 55, width: 200, height: 44))
        SiloButton("Ambiguous", id: "same")
        SiloButton("Duplicate", id: "same")
        SiloTextField("Level", id: "level", value: "", in: CGRect(x: 0, y: 0, width: 200, height: 44))
    }
    let map = SiloInteractionMap(targets: layout.targets)
    #expect(map.focusTarget(from: "name", moving: .forward)?.id == "level")
    #expect(map.focusTarget(from: "level", moving: .backward)?.id == "name")
    #expect(map.focusChange(to: "same") == nil)
}

@Test func invalidReleaseVelocityDoesNotDiscardTheFinalTranslation() {
    let map = directory()
    var session = SiloDragSession()
    _ = session.changed(from: CGPoint(x: 20, y: 65), translation: .zero, in: map)
    let last = CGSize(width: 12, height: -32)
    let bad = CGSize(width: 0, height: CGFloat.nan)
    guard case let .drag(_, drag) = session.ended(translation: last, velocity: bad, in: map) else {
        Issue.record("Missing end")
        return
    }
    #expect(drag.phase == .ended)
    #expect(drag.translation == last)
    #expect(drag.velocity == .zero)
}

@Test func decelerationIsBoundedAndIndependentOfFrameCadence() throws {
    let forward = try #require(SiloRowDeceleration(position: 1.25, velocity: 20, limit: 10))
    #expect(forward.start == 1.25)
    #expect(forward.destination == 5)
    #expect(forward.position(at: -1) == forward.start)
    #expect(forward.position(at: forward.duration) == 5)
    #expect(forward.position(at: 2) == 5)
    #expect(forward.position(at: forward.duration / 2) == 4.0625)
    let sixty = (0...30).map { forward.position(at: Double($0) / 60) }
    let fast = (0...60).map { forward.position(at: Double($0) / 120) }
    #expect(sixty == stride(from: 0, through: 60, by: 2).map { fast[$0] })
    #expect(fast == fast.sorted())
    let reverse = try #require(SiloRowDeceleration(position: 4.5, velocity: -90, limit: 10))
    #expect(reverse.destination == 0)
    #expect(reverse.duration < forward.duration)
    #expect(reverse.position(at: reverse.duration) == 0)
    #expect(SiloRowDeceleration(position: 9.75, velocity: 40, limit: 10)?.destination == 10)
}

@Test func noMomentumForRestBoundariesOrInvalidSamples() {
    #expect(SiloRowDeceleration(position: 2.6, velocity: 1, limit: 8) == nil)
    #expect(SiloRowDeceleration(position: 0, velocity: -20, limit: 8) == nil)
    #expect(SiloRowDeceleration(position: 8, velocity: 20, limit: 8) == nil)
    #expect(SiloRowDeceleration(position: 0, velocity: 20, limit: 0) == nil)
    #expect(SiloRowDeceleration(position: 0, velocity: .infinity, limit: 8) == nil)
    #expect(SiloRowDeceleration(position: .nan, velocity: -20, limit: 8) == nil)
    #expect(SiloRowDeceleration(position: 5, velocity: -20, limit: .nan) == nil)
}
