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
        #expect(layout.targets.allSatisfy { $0.frame.height == 46 && $0.frame.width >= 44 })
    }
}
