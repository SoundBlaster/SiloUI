import CitizenRecordFeature
import Testing

@Test func eachKeyStepMovesOneLineAndFivePercentOfTheTrack() {
    var scroll = RecordScroll(count: 20)
    #expect(scroll.visible == 0..<6)
    #expect(scroll.thumbHeight == 0.30)
    scroll.step(1)
    #expect(scroll.visible == 1..<7)
    #expect(scroll.thumbTop == 0.05)
    scroll.step(9)
    #expect(scroll.visible == 10..<16)
    #expect(scroll.thumbTop == 0.5)
}

@Test func aPartialRowIsRenderedAtBothEdgesDuringADrag() {
    var scroll = RecordScroll(count: 20)
    scroll.move(to: 4.25)
    #expect(scroll.visible == 4..<11)
    #expect(scroll.position == 4.25)
    scroll.move(to: .nan)
    #expect(scroll.position == 4.25)
    scroll.move(to: 14.6)
    #expect(scroll.visible == 14..<20)
    #expect(scroll.position == 14)
    scroll.step(-20)
    #expect(scroll.position == 0)
}

@Test func changingDensityKeepsTheTopEntryWhenPossible() {
    var scroll = RecordScroll(count: 20)
    scroll.step(7)
    scroll.setDensity(.spacious)
    #expect(scroll.visible == 7..<11)
    scroll.step(100)
    #expect(scroll.visible == 16..<20)
    scroll.setDensity(.compact)
    #expect(scroll.visible == 14..<20)
    #expect(scroll.thumbTop + scroll.thumbHeight == 1)
}

@Test(arguments: [0, 1, 3, 4, 5, 6])
func smallListsHaveNoPhantomRows(count: Int) {
    var scroll = RecordScroll(count: count)
    scroll.move(to: 12)
    #expect(scroll.thumbHeight == 1)
    #expect(scroll.thumbTop == 0)
    #expect(scroll.visible == 0..<count)
}

@Test func resizingTheLogClampsScrollAndRestoresTheSelectedDensity() {
    var scroll = RecordScroll(count: 20)
    scroll.step(14)
    scroll.setCapacity(10)
    #expect(scroll.visible == 10..<20)
    #expect(scroll.thumbTop == 0.5)
    scroll.setCapacity(30)
    #expect(scroll.visible == 0..<20)
    #expect(scroll.limit == 0)
    scroll.setDensity(.compact)
    #expect(scroll.visible == 0..<6)
}
