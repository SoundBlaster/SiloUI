import Foundation
import JudicialFeature
import SiloInteraction
import Testing
@testable import SiloDemo

@MainActor
private func map(for state: JudicialInteraction) -> SiloInteractionMap {
    let scene = JudicialScene(directory: state.directory, log: state.log, focus: state.focusedID,
                              portrait: nil, width: 390)
    return SiloInteractionMap(targets: scene.layout.targets)
}

@MainActor
@Test func judicialRoutesFocusSearchAndDossierEvents() throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    state.handle(.activate(id: "levels"))
    let controls = map(for: state)
    let request = state.handle(try #require(controls.activation(of: "find")))
    #expect(request == .focus("query"))
    #expect(state.directory.menu == .band)
    state.handle(try #require(controls.focusChange(to: "query")))
    #expect(state.directory.menu == nil)
    state.handle(try #require(controls.textChange("ellis", in: "query")))
    #expect(state.directory.matches.map(\.number) == ["42-061"])
    let submitted = state.handle(try #require(controls.submission(of: "query")))
    #expect(submitted == .focus(nil))

    let selected = try #require(map(for: state).activation(of: "file.42-061"))
    state.handle(selected)
    #expect(map(for: state).submission(of: "query") == nil)
    for digit in Directory.demoCode {
        let tap = try #require(map(for: state).activation(of: "key.\(digit)"))
        state.handle(tap)
    }
    let detail = map(for: state)
    #expect(detail.activation(of: "key.1") == nil)
    #expect(state.scrollValue("log") == "01–06 / 20")
    state.handle(try #require(detail.adjustment(.increment, of: "log")))
    #expect(state.scrollValue("log") == "02–07 / 20")
}

@MainActor
@Test func judicialScrollUsesCumulativeTranslationAndSettlesOnRelease() throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    var session = SiloDragSession()
    let controls = map(for: state)
    let frame = try #require(controls.targets.first { $0.id == "records" }?.frame)
    let start = CGPoint(x: frame.midX, y: frame.midY)
    func offset(_ rows: CGFloat) -> CGSize {
        CGSize(width: 0, height: -rows * JudicialScene.rowHeight)
    }
    for rows: CGFloat in [0.25, 1.25] {
        let change = session.changed(from: start, translation: offset(rows), in: map(for: state))
        state.handle(try #require(change))
        #expect(state.directory.position == Double(rows))
    }
    let end = session.ended(translation: offset(1.75), in: map(for: state))
    state.handle(try #require(end))
    #expect(state.scrollValue("records") == "3–10 / 18")
    state.handle(try #require(controls.adjustment(.decrement, of: "records")))
    #expect(state.directory.position == 1)
}

@MainActor
@Test(arguments: ["records", "log"])
func judicialPointerScrollMovesContentEvenOverTheTrack(id: String) throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    if id == "log" {
        state.handle(.activate(id: "file.42-061"))
        for digit in Directory.demoCode { state.handle(.activate(id: "key.\(digit)")) }
    }
    let frame = try #require(map(for: state).targets.first { $0.id == id }?.frame)
    let rowHeight = id == "log" ? frame.height / CGFloat(state.log.capacity) : JudicialScene.rowHeight
    let start = CGPoint(x: frame.maxX - 4, y: frame.minY + 1)
    var session = SiloDragSession(source: .indirectScroll)
    func scroll(by rows: CGFloat) throws {
        // The very first delta can already move past the top of the viewport.
        let offset = CGSize(width: 0, height: -rows * rowHeight)
        let first = session.changed(from: start, translation: offset, in: map(for: state))
        state.handle(try #require(first))
        let last = session.ended(translation: offset, in: map(for: state))
        state.handle(try #require(last))
    }
    try scroll(by: 3)
    #expect(state.directory.position == (id == "records" ? 3 : 0))
    #expect(state.log.position == (id == "log" ? 3 : 0))
    try scroll(by: -5)
    #expect(state.directory.position == 0)
    #expect(state.log.position == 0)
    #expect(state.deceleration == nil)
}

@MainActor
@Test func judicialRetainsTheSearchActionAcrossAnEmptyFieldHandoff() throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    let initial = map(for: state)
    #expect(initial.activation(of: "find") != nil)
    state.handle(.focusChanged(id: "query"))
    let clear = try #require(map(for: state).focusTarget(from: "query", moving: .forward))
    #expect(clear.id == "clear")
    state.handle(.focusChanged(id: clear.id))
    let cleared = state.handle(try #require(map(for: state).activation(of: clear.id)))
    #expect(cleared == .focus("query"))
    let restored = try #require(map(for: state).focusChange(to: "query"))
    state.handle(restored)
    #expect(state.focusedID == "query")
    state.handle(.focusChanged(id: nil))
    #expect(map(for: state).focusChange(to: clear.id) == nil)
}

@MainActor
@Test func judicialKeyboardRestoresTheOriginAcrossScreens() throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    func activate(_ id: String, expecting destination: String) throws {
        let controls = map(for: state)
        state.handle(try #require(controls.focusChange(to: id)))
        let result = state.handle(try #require(controls.activation(of: id)))
        #expect(result == .focus(destination))
        let next = try #require(map(for: state).focusChange(to: destination))
        state.handle(next)
    }
    try activate("order", expecting: "option.0")
    try activate("dismiss", expecting: "order")
    try activate("next", expecting: "file.42-069")
    try activate("file.42-069", expecting: "key.1")
    try activate("back", expecting: "file.42-069")
    try activate("previous", expecting: "file.42-061")
    try activate("file.42-061", expecting: "key.1")
    for digit in Directory.demoCode.dropLast() {
        try activate("key.\(digit)", expecting: "key.\(digit)")
    }
    try activate("key.1", expecting: "log")
    try activate("close", expecting: "file.42-061")
    #expect(state.focusedID == "file.42-061")
}

@MainActor
private func flick(_ state: inout JudicialInteraction, id: String = "records",
                   track: Bool = false, allowsInertia: Bool = true, cancel: Bool = false) throws {
    let controls = map(for: state)
    let frame = try #require(controls.targets.first { $0.id == id }?.frame)
    var session = SiloDragSession()
    let start = CGPoint(x: track ? frame.maxX - 4 : frame.midX, y: frame.midY)
    let delta = CGSize(width: 0, height: track ? 43 : -64.5)
    let began = session.changed(from: start, translation: delta, in: controls)
    state.handle(try #require(began))
    let end = cancel ? session.cancel() : session.ended(translation: delta, velocity: CGSize(width: 0, height: -860),
                                                         in: map(for: state))
    state.handle(try #require(end), allowsInertia: allowsInertia)
}

@MainActor
@Test func judicialPressYieldsToScrollAndATouchStopsOnlyTheMovingList() throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    state.handle(.focusChanged(id: "levels"))
    state.handle(.pressChanged(id: "file.42-064"))
    #expect(state.pressedID == "file.42-064")
    #expect(state.focusedID == "levels")
    try flick(&state)
    #expect(state.pressedID == nil)
    #expect(state.directory.position == 1.5)
    let motion = try #require(state.deceleration?.motion)
    #expect(motion.destination == 6)
    state.handle(.focusChanged(id: nil))
    state.advanceScroll(elapsed: motion.duration / 4)
    let current = state.directory.position
    #expect(current > 1.5 && current < motion.destination)
    state.handle(.interruptScroll(id: "log"))
    #expect(state.deceleration?.id == "records")
    state.handle(.interruptScroll(id: "records"))
    state.advanceScroll(elapsed: 1)
    #expect(state.deceleration == nil)
    #expect(state.directory.position == current.rounded())
    #expect(state.directory.page == .results)
}

@MainActor
@Test func judicialFlickStopsForCommandsAndRespectsDirectManipulation() throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    try flick(&state, track: true)
    #expect(state.directory.position == 2)
    #expect(state.deceleration == nil)
    try flick(&state, allowsInertia: false)
    #expect(state.directory.position == 4)
    #expect(state.deceleration == nil)
    try flick(&state, cancel: true)
    #expect(state.directory.position == 6)
    #expect(state.deceleration == nil)
    try flick(&state)
    #expect(state.deceleration != nil)
    state.handle(.adjust(id: "records", direction: .decrement))
    state.advanceScroll(elapsed: 1)
    #expect(state.directory.position == 7)
    try flick(&state)
    state.handle(.textChanged(id: "query", value: "ellis"))
    state.advanceScroll(elapsed: 1)
    #expect(state.deceleration == nil)
    #expect(state.directory.position == 0)
    #expect(state.directory.matches.count == 1)
    #expect(!map(for: state).targets.contains { $0.id == "records" })
}

@MainActor
@Test func judicialLogUsesItsOwnRowHeightAndLeavesTheDirectoryAlone() throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    state.handle(.activate(id: "file.42-061"))
    for digit in Directory.demoCode { state.handle(.activate(id: "key.\(digit)")) }
    try flick(&state, id: "log")
    let active = try #require(state.deceleration)
    #expect(active.id == "log")
    let frame = try #require(map(for: state).targets.first { $0.id == "log" }?.frame)
    let rowHeight = frame.height / CGFloat(state.log.capacity)
    #expect(abs(active.motion.start * rowHeight - 64.5) < 0.001)
    #expect(active.motion.destination == 10)
    state.advanceScroll(elapsed: active.motion.duration)
    #expect(state.deceleration == nil)
    #expect(state.scrollValue("log") == "11–16 / 20")
    #expect(state.directory.position == 0)
    try flick(&state, id: "log")
    state.advanceScroll(elapsed: 1)
    #expect(state.log.position == state.log.limit)
    try flick(&state, id: "log")
    #expect(state.deceleration == nil)
}

@MainActor
@Test(arguments: [8, 60, 120])
func judicialFlickCarriesPastTheDragWithSparseOrFrequentFrames(hertz: Int) throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    let controls = map(for: state)
    let row = try #require(controls.targets.first { $0.id == "file.42-067" })
    let start = CGPoint(x: row.frame.midX, y: row.frame.midY)
    var session = SiloDragSession()
    let delta = CGSize(width: 0, height: -3 * JudicialScene.rowHeight)
    let began = session.changed(from: start, translation: delta, in: controls)
    state.handle(try #require(began))
    let release = CGSize(width: 0, height: -750)
    let end = session.ended(translation: delta, velocity: release, in: map(for: state))
    state.handle(try #require(end))
    #expect(state.scrollValue("records") == "4–11 / 18")
    #expect(state.deceleration?.id == "records")
    for frame in 1...hertz {
        state.advanceScroll(elapsed: Double(frame) / Double(hertz))
    }
    #expect(state.deceleration == nil)
    #expect(state.scrollValue("records") == "7–14 / 18")
    #expect(map(for: state).activation(of: "file.42-073") != nil)
}
