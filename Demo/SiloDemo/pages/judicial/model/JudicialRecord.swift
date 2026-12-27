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
            SiloHStack(spacing: 5) {
                for index in 0..<Directory.demoCode.count {
                    slot(index)
                }
            }.frame(height: 49).padding(horizontal: 29, vertical: 19)
            SiloText(directory.rejected ? "INVALID CODE  /  TRY AGAIN" : "ENTER SIX DIGITS",
                     size: 13, ink: directory.rejected ? .amber : .cyan, alignment: .center, font: .terminal)
                .frame(height: 26)
            keys.padding(horizontal: 31)
            if height > Self.baseHeight { SiloSpacer() }
            SiloText("DEMO CODE   " + Directory.demoCode, ink: .phosphor, alignment: .center, font: .terminal)
                .frame(height: .infinity)
        }
    }

    private func slot(_ index: Int) -> some SiloComponent {
        SiloPanel(border: nil) {
            SiloShape(ink: .cyan, intensity: 0.65, traceID: "slot.\(index)") {
                .outline($0.insetBy(dx: 0.45, dy: 0.45), width: 0.9)
            }
            if index == directory.digits.count {
                SiloShape(ink: .amber, intensity: 0.73, traceID: "focus") {
                    .outline($0.insetBy(dx: 2.5, dy: 2.5), width: 1.8)
                }
            } else if index < directory.digits.count {
                for axis in 0..<4 {
                    let angle = CGFloat(axis) * .pi / 4
                    let dx = cos(angle) * 8
                    let dy = sin(angle) * 8
                    SiloShape(ink: .highlight) { rect in
                        .path([CGPoint(x: rect.midX - dx, y: rect.midY - dy),
                               CGPoint(x: rect.midX + dx, y: rect.midY + dy)], width: 1.8)
                    }
                }
            }
        }
    }

    private var keys: some SiloComponent {
        SiloVStack(spacing: 8) {
            for row in 0..<3 {
                SiloHStack(spacing: 8) {
                    for column in 1...3 {
                        let digit = row * 3 + column
                        SiloButton(String(digit), id: "key.\(digit)", size: 23).frame(height: 46)
                    }
                }
            }
            SiloHStack(spacing: 8) {
                SiloButton("CLEAR", id: "clearCode", ink: .cyan).frame(height: 46)
                SiloButton("0", id: "key.0", size: 23).frame(height: 46)
                SiloButton("‹  DEL", id: "erase", label: "Delete digit", ink: .cyan).frame(height: 46)
            }
        }
    }

    func detail(_ person: CitizenRecord) -> some SiloComponent {
        let layout = RecordLayout(scroll: log, extraHeight: height - Self.baseHeight)
        return SiloVStack(alignment: .center) {
            fileBar(person)
            RecordLayer(record: person, layout: layout,
                        portrait: person.number == "42-061" ? portrait : nil)
                .frame(width: layout.size.width, height: layout.size.height).padding(vertical: 9)
            assignment(person.level).padding(horizontal: 8, vertical: 13)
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
    let layout: RecordLayout
    let portrait: SceneImage?

    func render(in output: inout SiloLayout) {
        var scene = RecordScene.make(record, layout: layout, portrait: portrait)
        if portrait == nil {
            let rect = RecordLayout.photo.insetBy(dx: 3, dy: 3)
            scene.draw(.hatch(rect, spacing: 5), ink: .cyan, intensity: 0.25)
            scene.draw(.text("NO PHOTO", in: rect, size: 12, alignment: .center), ink: .cyan)
        }
        output.add(scene, at: .zero)
        let details = layout.scroll.visible.map { record.log[$0].date + " " + record.log[$0].note }
        output.register("log", label: "Service log, " + details.joined(separator: ", "),
                        in: layout.entries, role: .scroll)
    }
}
