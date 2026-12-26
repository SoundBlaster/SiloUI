import CitizenRecordFeature
import Foundation
import JudicialFeature
import SiloComponents
import SiloCore

extension JudicialScene {
    private func fileBar(_ person: CitizenRecord) -> some SiloComponent {
        SiloPanel(box(8, 68, 344, 46), border: nil) {
            SiloButton("‹  RESULTS", id: "back", in: box(1, 1, 103, 44))
            SiloText("FILE  /  " + person.number, in: box(115, 1, 224, 44), size: 14,
                     ink: .cyan, alignment: .trailing, font: .terminal)
        }
    }

    func keypad(_ person: CitizenRecord) -> some SiloComponent {
        let slots = directory.digits.count
        return SiloPanel(box(0, 0, 360, 604), border: nil) {
            fileBar(person)
            SiloShape(.hatch(box(8, 128, 344, 12), spacing: 5), ink: .cyan, intensity: 0.52)
            SiloText("RESTRICTED ACCESS", in: box(8, 153, 344, 32), size: 23, ink: .amber, alignment: .center)
            SiloText((person.givenName + " " + person.familyName).uppercased(),
                     in: box(8, 183, 344, 26), size: 16, alignment: .center)
            for index in 0..<Directory.demoCode.count {
                let slot = box(29 + CGFloat(index) * 51, 226, 46, 49)
                SiloShape(.outline(slot, width: 0.9), ink: .cyan, intensity: 0.65, traceID: "slot.\(index)")
                if index == slots {
                    SiloShape(.outline(slot.insetBy(dx: 2, dy: 2), width: 1.8), ink: .amber,
                              intensity: 0.73, traceID: "focus")
                }
                if index < slots {
                    for axis in 0..<4 {
                        let a = CGFloat(axis) * .pi / 4
                        let dx = cos(a) * 8
                        let dy = sin(a) * 8
                        SiloShape(.path([CGPoint(x: slot.midX - dx, y: slot.midY - dy),
                                         CGPoint(x: slot.midX + dx, y: slot.midY + dy)], width: 1.8), ink: .highlight)
                    }
                }
            }
            SiloText(directory.rejected ? "INVALID CODE  /  TRY AGAIN" : "ENTER SIX DIGITS",
                     in: box(8, 282, 344, 26), size: 13, ink: directory.rejected ? .amber : .cyan,
                     alignment: .center, font: .terminal)
            for digit in 1...9 {
                let x = 31 + ((digit - 1) % 3) * 102
                let y = 320 + ((digit - 1) / 3) * 54
                SiloButton(String(digit), id: "key.\(digit)", in: box(CGFloat(x), CGFloat(y), 94, 46),
                           ink: .phosphor, size: 23)
            }
            SiloButton("CLEAR", id: "clearCode", in: box(31, 482, 94, 46), ink: .cyan)
            SiloButton("0", id: "key.0", in: box(133, 482, 94, 46), size: 23)
            SiloButton("‹  DEL", id: "erase", in: box(235, 482, 94, 46), label: "Delete digit", ink: .cyan)
            SiloText("DEMO CODE   " + Directory.demoCode, in: box(8, 549, 344, 30), size: 14,
                     ink: .phosphor, alignment: .center, font: .terminal)
        }
    }

    func detail(_ person: CitizenRecord) -> some SiloComponent {
        let level = CGFloat(person.level - 1) / 143
        let marker = 14 + 302 * level
        return SiloPanel(box(0, 0, 360, 604), border: nil) {
            fileBar(person)
            RecordLayer(record: person, layout: RecordLayout(scroll: log),
                        portrait: person.number == "42-061" ? portrait : nil)
            SiloPanel(box(8, 386, 344, 122)) {
                SiloText("ASSIGNED LEVEL", in: box(14, 9, 150, 24), ink: .phosphor)
                SiloText(String(format: "%03d / 144", person.level), in: box(183, 9, 146, 24),
                         size: 15, ink: .amber, alignment: .trailing, font: .terminal)
                SiloShape(.hatch(box(14, 46, 316, 27), spacing: 4), intensity: 0.5)
                for tick in 0...12 {
                    let x = 14 + CGFloat(tick) * 316 / 12
                    SiloShape(.fill(box(x, 46, 1, 27)), intensity: 0.7)
                }
                SiloShape(.fill(box(marker, 42, 14, 35)), ink: .amber)
                SiloText("UPPER", in: box(14, 85, 86, 22), size: 12, ink: .cyan)
                SiloText("MIDDLE", in: box(122, 85, 100, 22), size: 12, ink: .cyan, alignment: .center)
                SiloText("LOWER", in: box(244, 85, 86, 22), size: 12, ink: .cyan, alignment: .trailing)
            }
            SiloButton("CLOSE FILE", id: "close", in: box(8, 535, 200, 46), style: .filled)
            SiloButton("↑", id: "logUp", in: box(218, 535, 62, 46), label: "Previous entry", size: 20)
            SiloButton("↓", id: "logDown", in: box(290, 535, 62, 46), label: "Next entry", size: 20)
        }
    }
}

private struct RecordLayer: SiloComponent {
    let record: CitizenRecord
    let layout: RecordLayout
    let portrait: SceneImage?

    func render(in output: inout SiloLayout) {
        var scene = RecordScene.make(record, layout: layout, portrait: portrait)
        if portrait == nil {
            let rect = RecordLayout.photo.insetBy(dx: 3, dy: 3)
            scene.draw(.hatch(rect, spacing: 5), ink: .cyan, intensity: 0.25)
            scene.draw(.text("NO PHOTO", in: rect, size: 12, alignment: .center), ink: .cyan)
        }
        output.add(scene, at: CGPoint(x: 0, y: 130))
        let details = layout.scroll.visible.map { record.log[$0].date + " " + record.log[$0].note }
        output.register("log", label: "Service log, " + details.joined(separator: ", "),
                        in: RecordLayout.entries.offsetBy(dx: 0, dy: 130), role: .scroll)
    }
}
