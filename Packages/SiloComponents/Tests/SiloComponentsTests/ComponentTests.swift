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
