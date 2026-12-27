import Foundation
import JudicialFeature
import SiloInteraction
import Testing
@testable import SiloDemo

@MainActor
private func map(for state: JudicialInteraction) -> SiloInteractionMap {
    let scene = JudicialScene(directory: state.directory, log: state.log, editing: false, portrait: nil, width: 390)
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
