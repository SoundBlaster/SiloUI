import Foundation
import SiloComponents
import SiloCore
import Testing

@Test func scrollingClipsDrawingAndActionsTogether() {
    let layout = SiloLayout(size: CGSize(width: 200, height: 90)) {
        SiloPanel(CGRect(x: 10, y: 10, width: 160, height: 70)) {
            SiloScrollView("Directory", id: "list", in: CGRect(x: 10, y: 10, width: 140, height: 50),
                           height: 200, offset: 45) {
                for i in 0..<5 {
                    SiloButton("ROW", id: String(i), in: CGRect(x: 0, y: i * 40, width: 130, height: 40))
                }
            }
        }
    }
    #expect(layout.scene.elements.allSatisfy { $0.traceID == nil })
    #expect(layout.targets.map(\.id) == ["1", "2", "list"])
    #expect(layout.targets.first?.frame == CGRect(x: 20, y: 20, width: 130, height: 35))
    #expect(layout.targets[1].frame == CGRect(x: 20, y: 55, width: 130, height: 15))
    #expect(layout.scene.elements.first?.clip == CGRect(x: 20, y: 20, width: 140, height: 50))
}

@Test func progressClampsAndFieldRetainsItsLabel() {
    let bar = CGRect(x: 0, y: 50, width: 100, height: 5)
    let form = SiloLayout(size: CGSize(width: 100, height: 60)) {
        SiloTextField("Name", id: "q", value: "ELLIS", in: CGRect(x: 0, y: 0, width: 100, height: 44), focused: true)
        SiloProgressBar(2, in: bar)
    }
    #expect(form.scene.elements.compactMap(\.traceID) == ["field.q"])
    #expect(form.targets.first?.label == "Name")
    #expect(form.scene.elements.last?.primitive == .fill(bar))
}

@Test func keyboardFocusFollowsTheVisibleClipWithoutAddingHistory() throws {
    let layout = SiloLayout(size: CGSize(width: 160, height: 64)) {
        SiloScrollView("Rows", id: "list", offset: 32) {
            SiloVStack {
                SiloButton("One", id: "one")
                SiloButton("Two", id: "two")
                SiloButton("Three", id: "three")
            }
        }
    }
    let frame = try #require(layout.targets.first { $0.id == "one" }?.frame)
    #expect(frame.height == 12)
    let focused = layout.scene(focusedOn: "one")
    let marks = focused.elements.dropFirst(layout.scene.elements.count)
    #expect(marks.filter { $0.ink == .amber }.count == 4)
    #expect(marks.allSatisfy { $0.clip == frame && $0.traceID == nil })
    #expect(layout.scene(focusedOn: nil) == layout.scene)
    #expect(layout.scene(focusedOn: "gone") == layout.scene)

    let pressed = layout.scene(focusedOn: "one", pressed: "one")
    let feedback = pressed.elements.dropFirst(layout.scene.elements.count)
    #expect(feedback.first?.primitive == .fill(frame))
    #expect(feedback.suffix(marks.count).elementsEqual(marks))
    #expect(feedback.allSatisfy { $0.clip == frame && $0.traceID == nil })
    #expect(layout.scene(focusedOn: nil, pressed: "list") == layout.scene)
    #expect(layout.scene(focusedOn: nil, pressed: "gone") == layout.scene)

    let ambiguous = SiloLayout(size: CGSize(width: 120, height: 44)) {
        SiloButton("First", id: "same")
        SiloButton("Second", id: "same")
    }
    #expect(ambiguous.scene(focusedOn: "same") == ambiguous.scene)
    #expect(ambiguous.scene(focusedOn: nil, pressed: "same") == ambiguous.scene)
}

@Test func selectFitsViewportAndFlipsAboveLowAnchor() {
    let viewport = CGRect(x: 0, y: 0, width: 500, height: 400)
    let anchor = CGRect(x: 400, y: 350, width: 80, height: 30)
    let menu = SiloSelectLayout(anchor: anchor, viewport: viewport, count: 30)
    #expect(viewport.contains(menu.frame))
    #expect(menu.frame.maxY == anchor.minY)
    #expect(menu.pageSize == 8)
    let scene = SiloLayout(size: menu.frame.size) { SiloSelect(counter: "1 / 30", hint: "ENTER") }
    #expect(scene.scene.elements.count == 5)
}

@Test func pinPanelPreservesKeypadTargets() {
    for count in 0...6 {
        let panel = SiloPINPanel(filled: count, prompt: "PIN")
        let layout = SiloLayout(size: CGSize(width: 380, height: 340)) { panel }
        #expect(layout.targets.map(\.id) == (1...9).map { "key.\($0)" } + ["clearCode", "key.0", "erase"])
        let focus = layout.scene.elements.filter { $0.traceID == SiloPINPanel.focusTraceID }
        #expect(focus.count == (count < 6 ? 1 : 0))
        if let element = focus.first {
            guard case let .outline(rect, _) = element.primitive else {
                Issue.record("Expected a traceable PIN outline")
                return
            }
            #expect(element.ink == .amber && element.clip.contains(rect))
        }
        #expect(layout.targets.allSatisfy { $0.frame.height == 46 && $0.frame.width >= 44 })
    }
}

@Test func disabledKeypadKeepsPromptAndDropsActionsAndFocus() {
    let layout = SiloLayout(size: CGSize(width: 384, height: 321)) {
        SiloPINPanel(filled: 0, prompt: "WAIT", rejected: true, isEnabled: false)
    }
    #expect(layout.targets.isEmpty)
    #expect(!layout.scene.elements.contains { $0.traceID == SiloPINPanel.focusTraceID })
    let labels = layout.scene.elements.compactMap { element -> (String, Double)? in
        guard case let .text(text, _, _, _) = element.primitive else { return nil }
        return (text, element.intensity)
    }
    #expect(labels.count == 13)
    #expect(labels.first?.0 == "WAIT" && labels.first?.1 == 1)
    #expect(labels.dropFirst().allSatisfy { $0.1 < 0.5 })
}

@Test func levelScaleSharesTrackWithPointerAndPreservesButtonBounds() throws {
    let track = CGRect(x: 12, y: 10, width: 200, height: 14)
    let scale = SiloLevelScale(steps: 20)
    for i in 0...20 {
        #expect(scale.step(atX: 12 + CGFloat(i * 10), in: track) == i)
    }
    #expect(scale.step(atX: 16.9, in: track) == 0)
    #expect(scale.step(atX: 17, in: track) == 1)
    #expect(scale.step(atX: 213, in: track) == nil)
    #expect(scale.step(atX: 0, in: .zero) == nil)
    let box = CGRect(x: 0, y: 30, width: 224, height: 42)
    let layout = SiloLayout(size: CGSize(width: 224, height: 72)) {
        scale.bar(level: 0.5, in: track)
        SiloButton("RESET", id: "reset", in: box, style: .plain, alignment: .leading, titleInset: 14)
    }
    #expect(layout.scene.elements.prefix(20).filter { $0.ink == .phosphor }.count == 10)
    #expect(layout.targets.first?.frame == box)
    #expect(layout.scene.elements.last?.primitive == .text("RESET", in: box.insetBy(dx: 14, dy: 2), size: 15, alignment: .leading))
}

@Test func progressCountsCompletedSegmentsWithoutChangingEditableLevels() {
    let scale = SiloLevelScale(steps: 20)
    let track = CGRect(x: 0, y: 0, width: 200, height: 12)
    let layout = SiloLayout(size: CGSize(width: 200, height: 30)) {
        scale.bar(level: 0.549, in: track, rounding: .down)
        scale.bar(level: 0.549, in: track.offsetBy(dx: 0, dy: 16))
    }
    let segments = layout.scene.elements
    #expect(segments.count == 40)
    #expect(segments.prefix(20).filter { $0.ink == .phosphor }.count == 10)
    #expect(segments.suffix(20).filter { $0.ink == .phosphor }.count == 11)
}

@Test func completedStepsRespectExactThresholdsAndTheirNeighbors() {
    let scale = SiloLevelScale(steps: 100)
    let track = CGRect(x: 0, y: 0, width: 1_000, height: 12)
    func completed(_ fraction: Double) -> Int {
        let layout = SiloLayout(size: track.size) {
            scale.bar(level: fraction, in: track, rounding: .down)
        }
        return layout.scene.elements.filter { $0.ink == .phosphor }.count
    }

    #expect(completed(29.0 / 100) == 29)
    for i in 0...100 {
        let fraction = Double(i) / 100
        #expect(completed(fraction) == i)
        #expect(completed(fraction.nextDown) == max(0, i - 1))
        #expect(completed(fraction.nextUp) == i)
    }
}

@Test func statusReservesActivityAndKeepsActionInPlace() throws {
    let frame = CGRect(x: 300, y: 0, width: 100, height: 30)
    for active in [false, true] {
        let bar = SiloLayout(size: CGSize(width: 400, height: 30)) {
            SiloStatusBar("LOG", message: "Reading", captionWidth: 100, trailingWidth: 100, activity: active,
                          action: SiloButton("Help", id: "help", in: frame, style: .plain))
        }
        #expect(bar.targets.map(\.frame) == [frame])
        let traces = bar.scene.elements.filter { $0.traceID == SiloActivityIndicator.traceID }
        #expect(traces.count == (active ? 1 : 0))
        let message = try #require(bar.scene.elements.first { element in
            if case .text("Reading", _, _, _) = element.primitive { return true }
            return false
        })
        if case let .text(_, rect, _, _) = message.primitive {
            #expect(rect.minX == (active ? 124 : 100))
            #expect(rect.maxX == frame.minX)
        }
    }
}

@Test func dialogKeepsActionOrderAndTitleInsets() throws {
    let dialog = SiloLayout(size: CGSize(width: 501, height: 190)) {
        SiloDialog("Retry?", detailLines: ["First", "Second"], actions: [
            .init("Yes", id: "retry", titleWidth: 30),
            .init("No", id: "cancel", titleWidth: 20)
        ], focusedID: "retry")
    }
    #expect(dialog.targets.map(\.id) == ["retry", "cancel"])
    let first = try #require(dialog.targets.first)
    #expect(first.frame == CGRect(x: 194, y: 147, width: 54, height: 26))
    #expect(dialog.targets.last?.frame.minX == first.frame.maxX + 16)
    #expect(dialog.scene.elements.contains { element in
        if case let .text("Yes", rect, _, _) = element.primitive {
            return element.ink == .amber && rect.minX == first.frame.minX + 12
        }
        return false
    })
}

@Test func narrowStatusDropsIndicatorWhenItCannotFit() {
    let bar = SiloLayout(size: CGSize(width: 100, height: 30)) {
        SiloStatusBar("LOG", message: "Reading", captionWidth: 80, trailingWidth: 30, activity: true)
    }
    #expect(bar.scene.elements.count == 1)
    #expect(bar.scene.elements.allSatisfy { $0.traceID == nil })
}

@Test func activityContourFollowsItsParentAndKeepsItsInk() throws {
    let pending = SiloLayout(size: CGSize(width: 250, height: 130)) {
        SiloPanel(CGRect(x: 5, y: 4, width: 201, height: 101), border: nil) {
            SiloDialog("Loading", activity: true)
        }
    }
    let contour = try #require(pending.scene.elements.first { $0.traceID == SiloActivityIndicator.traceID })
    #expect(contour.ink == .phosphor)
    #expect(contour.primitive == .outline(CGRect(x: 97.5, y: 14, width: 16, height: 16), width: 1))
    #expect(pending.targets.isEmpty)
}

@Test func scrollThumbTracksBothEndsAndFitsShortViewports() {
    let box = CGRect(x: 36, y: 10, width: 3, height: 100)
    func thumb(_ offset: CGFloat, content: CGFloat = 500, minimum: CGFloat = 18) -> [Primitive] {
        let layout = SiloLayout(size: CGSize(width: 40, height: 120)) {
            SiloScrollBar(in: box, content: content, viewport: 100, offset: offset, minimumLength: minimum)
        }
        #expect(layout.targets.isEmpty)
        return layout.scene.elements.map(\.primitive)
    }
    #expect(thumb(0, content: 100).isEmpty)
    #expect(thumb(-10) == [.fill(CGRect(x: 36, y: 10, width: 3, height: 20))])
    #expect(thumb(200) == [.fill(CGRect(x: 36, y: 50, width: 3, height: 20))])
    #expect(thumb(500) == [.fill(CGRect(x: 36, y: 90, width: 3, height: 20))])
    #expect(thumb(900, content: 1000) == [.fill(CGRect(x: 36, y: 92, width: 3, height: 18))])
    #expect(thumb(5, minimum: 150) == [.fill(box)])
}
