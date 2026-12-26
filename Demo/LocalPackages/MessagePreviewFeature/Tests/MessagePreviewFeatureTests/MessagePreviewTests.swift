import Testing
import MessagePreviewFeature

private let sample = PreviewMessage(sender: "Dispatch", subject: "Test", time: "08:10")

@Test func outerPanelOpensBeforeCard() {
    var preview = MessagePreview(message: sample, isOpen: false)
    preview.play(.opening, at: 0)
    preview.advance(to: MessagePreview.panelDuration)
    #expect(preview.frame.panel == 1)
    #expect(preview.frame.card == 0)
    #expect(preview.frame.cardScale == 0.55)
    preview.advance(to: 0.75)
    #expect(preview.frame.card > 0 && preview.frame.card < 1)
    preview.advance(to: 1.1)
    #expect(preview.frame.cardScale == 1)
    #expect(preview.direction == nil)
}

@Test func aReversalKeepsItsPositionAndCancelsTheOldTarget() {
    var preview = MessagePreview(message: sample)
    preview.play(.closing, at: 9)
    preview.advance(to: 9.3)
    let partial = preview.frame
    preview.play(.opening, at: 9.3)
    #expect(preview.frame == partial)
    preview.advance(to: 10)
    #expect(preview.progress == 1)
    #expect(preview.direction == nil)
}

@Test func scrubbingAndPausingFreezeTime() {
    var preview = MessagePreview(message: sample, isOpen: false)
    preview.play(.opening, at: 1)
    preview.pause(at: 1.2)
    let paused = preview.frame
    preview.advance(to: 4)
    #expect(preview.frame == paused)
    preview.play(.opening, at: 5)
    preview.seek(to: 0.75)
    preview.advance(to: 10)
    #expect(preview.progress == 0.75)
    #expect(preview.direction == nil)
    preview.seek(to: -1)
    #expect(preview.progress == 0)
}

@Test func instantSkipsAllMotion() {
    var preview = MessagePreview(message: sample)
    preview.play(.closing, at: 2)
    preview.play(.opening, at: 2.1, instant: true)
    #expect(preview.progress == 1)
    preview.play(.closing, at: 3, instant: true)
    #expect(preview.progress == 0)
    #expect(preview.direction == nil)
}
