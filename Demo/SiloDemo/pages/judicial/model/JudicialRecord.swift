import CitizenRecordFeature
import Foundation
import JudicialFeature
import SiloComponents
import SiloCore

extension JudicialScene {
    private func fileBar(_ person: CitizenRecord) -> some SiloComponent {
        SiloHStack(spacing: 12) {
            SiloButton("‹  RESULTS", id: "back").frame(width: 104)
            SiloText("FILE  /  " + person.number, ink: .cyan, alignment: .trailing, font: .terminal)
        }.padding(8)
    }

    func keypad(_ person: CitizenRecord) -> some SiloComponent {
        SiloVStack {
            fileBar(person)
            if height > Self.baseHeight { SiloSpacer() }
            SiloShape(ink: .cyan, intensity: 0.52) { .hatch($0, spacing: 5) }
                .frame(height: 12).padding(horizontal: 8, vertical: 7)
            SiloText("RESTRICTED ACCESS", size: 23, ink: .amber, alignment: .center).frame(height: 34)
            SiloText((person.givenName + " " + person.familyName).uppercased(), size: 16, alignment: .center)
                .frame(height: 26)
            SiloPINPanel(filled: directory.digits.count,
                         prompt: directory.rejected ? "INVALID CODE  /  TRY AGAIN" : "ENTER SIX DIGITS",
                         rejected: directory.rejected)
            if height > Self.baseHeight { SiloSpacer() }
            SiloText("DEMO CODE   " + Directory.demoCode, ink: .phosphor, alignment: .center, font: .terminal)
                .frame(height: .infinity)
        }
    }

    func detail(_ person: CitizenRecord) -> some SiloComponent {
        SiloVStack {
            fileBar(person)
            RecordLayer(record: person, scroll: log,
                        portrait: person.number == "42-061" ? portrait : nil)
                .padding(horizontal: 8 - RecordLayout.borderInset)
            assignment(person.level).padding(8)
            SiloHStack(spacing: 10) {
                SiloButton("CLOSE FILE", id: "close", style: .filled).frame(height: 46)
                if log.limit > 0 {
                    SiloButton("↑", id: "logUp", label: "Previous entry", size: 20).frame(width: 62, height: 46)
                    SiloButton("↓", id: "logDown", label: "Next entry", size: 20).frame(width: 62, height: 46)
                }
            }.padding(horizontal: 8, vertical: 14)
        }.frame(height: .infinity)
    }

    private func assignment(_ level: Int) -> some SiloComponent {
        let fraction = CGFloat(level - 1) / 143
        return SiloPanel {
            SiloVStack(spacing: 10) {
                SiloHStack {
                    SiloText("ASSIGNED LEVEL", ink: .phosphor)
                    SiloText(String(format: "%03d / 144", level), size: 15, ink: .amber,
                             alignment: .trailing, font: .terminal)
                }.frame(height: 24)
                SiloPanel(border: nil) {
                    SiloShape(intensity: 0.5) { .hatch($0, spacing: 4) }.padding(vertical: 4)
                    for tick in 0...12 {
                        SiloShape(intensity: 0.7) { rect in
                            .fill(CGRect(x: (rect.width - 1) * CGFloat(tick) / 12, y: 4, width: 1, height: 27))
                        }
                    }
                    SiloShape(ink: .amber) { rect in
                        .fill(CGRect(x: (rect.width - 14) * fraction, y: 0, width: 14, height: rect.height))
                    }
                }.frame(height: 35)
                SiloHStack {
                    SiloText("UPPER", size: 12, ink: .cyan)
                    SiloText("MIDDLE", size: 12, ink: .cyan, alignment: .center)
                    SiloText("LOWER", size: 12, ink: .cyan, alignment: .trailing)
                }.frame(height: 22)
            }.padding(horizontal: 14, vertical: 10)
        }.frame(height: 122)
    }
}

private struct RecordLayer: SiloComponent {
    let record: CitizenRecord
    let scroll: RecordScroll
    let portrait: SceneImage?

    func render(in output: inout SiloLayout) {
        let layout = RecordLayout(scroll: scroll, size: output.bounds.size)
        var scene = RecordScene.make(record, layout: layout, portrait: portrait)
        if portrait == nil {
            let rect = layout.photo.insetBy(dx: 3, dy: 3)
            scene.draw(.hatch(rect, spacing: 5), ink: .cyan, intensity: 0.25)
            scene.draw(.text("NO PHOTO", in: rect, size: 12, alignment: .center), ink: .cyan)
        }
        output.add(scene, at: .zero)
        let details = layout.scroll.visible.map { record.log[$0].date + " " + record.log[$0].note }
        output.register("log", label: "Service log, " + details.joined(separator: ", "),
                        in: layout.entries, role: .scroll)
    }
}
