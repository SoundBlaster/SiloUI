import CitizenRecordFeature
import JudicialFeature
import Testing

private func sample() -> Directory {
    let people = (0..<18).map { index in
        CitizenRecord(givenName: "Test", familyName: index == 11 ? "Ellis" : "Wu", number: "45-\(100 + index)",
                      occupation: "Operator", level: 144 - index * 7, log: [])
    }
    return Directory(citizens: people)
}

@Test func directoryCombinesFiltersAndBoundsScrolling() {
    var directory = sample()
    directory.move(to: 7.5)
    #expect(directory.visible == 7..<16)
    directory.move(to: .infinity)
    #expect(directory.position == 7.5)
    directory.move(to: 200)
    #expect(directory.visible == 10..<18)
    directory.toggle(.band)
    directory.filter(.lower)
    #expect(directory.menu == nil)
    #expect(directory.matches.count == 7)
    directory.search("  ELLIS  45-111")
    #expect(directory.matches.isEmpty)
    #expect(directory.position == 0)
    directory.filter(.middle)
    #expect(directory.matches.map(\.number) == ["45-111"])
    directory.clear()
    directory.sort(.name)
    #expect(directory.matches.first?.familyName == "Ellis")
    directory.sort(.level)
    #expect(directory.matches.first?.level == 25)
}

@Test func keypadRejectsAndRestoresPosition() {
    var directory = sample()
    directory.move(to: 7)
    directory.open(number: "45-111")
    for _ in 0..<6 { directory.enter(0) }
    #expect(directory.rejected)
    #expect(directory.digits.isEmpty)
    directory.enter(1)
    directory.erase()
    for digit in Directory.demoCode.compactMap(\.wholeNumberValue) { directory.enter(digit) }
    #expect(directory.page == .detail(directory.matches[11]))
    #expect(directory.digits.isEmpty)
    directory.back()
    #expect(directory.page == .results)
    #expect(directory.position == 7)
}

@Test func menuChangesViewportAndClosingClampsOffset() {
    var directory = sample()
    directory.toggle(.order)
    directory.move(to: 14)
    #expect(directory.visible == 14..<18)
    directory.dismissMenu()
    #expect(directory.visible == 10..<18)
    directory.toggle(.band)
    directory.move(to: 14)
    directory.open(number: "45-117")
    directory.back()
    #expect(directory.visible == 10..<18)
}

@Test func resizingTheWindowPreservesTheInspectedRowAndMenuBudget() {
    var directory = sample()
    directory.setPageSize(20)
    #expect(directory.visible == 0..<18)
    directory.toggle(.order)
    #expect(directory.capacity == 16)
    directory.dismissMenu()
    directory.open(number: "45-117")
    directory.setPageSize(8)
    directory.back()
    #expect(directory.visible == 10..<18)
    directory.setPageSize(13)
    #expect(directory.visible == 5..<18)
}
