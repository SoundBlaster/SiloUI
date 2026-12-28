import SiloInteraction
import Testing

@Test func selectPreservesSourceIndicesAndCommittedChoice() {
    var state = SiloSelectState(options: ["Все", "База", "Silo", "База 2"], selected: 2)
    state.search("баз")
    #expect(state.highlighted == 1)
    state.move(by: 9)
    #expect(state.highlighted == 3)
    #expect(state.selected == 2)
    state.search("missing")
    state.move(by: -1)
    #expect(state.highlighted == nil)
    state.search("")
    #expect(state.highlighted == 2)
}
