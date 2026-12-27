import Foundation
import SiloComponents
import SiloCore
import Testing

@Test(arguments: [280, 360, 391, 640])
func nestedLayoutKeepsDrawingAndTargetsTogether(width: Int) {
    let w = CGFloat(width)
    let layout = SiloLayout(size: CGSize(width: w, height: 112)) {
        SiloPanel {
            SiloVStack(spacing: 8) {
                SiloHStack(spacing: 6) {
                    SiloTextField("Name", id: "query", value: "")
                    SiloButton("GO", id: "go").frame(width: 48)
                }
                SiloHStack(spacing: 8) {
                    for id in ["levels", "sort"] {
                        SiloButton(id, id: id)
                    }
                }
            }.padding(8)
        }
    }
    let expected = [
        CGRect(x: 8, y: 8, width: w - 70, height: 44),
        CGRect(x: w - 56, y: 8, width: 48, height: 44),
        CGRect(x: 8, y: 60, width: (w - 24) / 2, height: 44),
        CGRect(x: w / 2 + 4, y: 60, width: (w - 24) / 2, height: 44)
    ]
    #expect(layout.targets.map(\.frame) == expected)
    #expect(layout.scene.elements.filter { $0.traceID != nil }.map(\.clip) == expected)
    #expect(layout.scene.elements.compactMap(\.traceID) == ["field.query", "button.go", "button.levels", "button.sort"])
    for element in layout.scene.elements where element.traceID != nil {
        guard case let .outline(rect, line) = element.primitive else {
            Issue.record("Missing outline")
            continue
        }
        #expect(rect == element.clip.insetBy(dx: line / 2, dy: line / 2))
    }
}

@Test func alignmentUsesOnlyTheCrossAxis() {
    let layout = SiloLayout(size: CGSize(width: 210, height: 100)) {
        SiloVStack(alignment: .trailing) {
            SiloHStack(alignment: .bottom) {
                SiloButton("A", id: "a").frame(width: 60, height: 20)
                SiloSpacer()
                SiloButton("B", id: "b").frame(width: 40)
            }.frame(width: 160)
            SiloSpacer()
            SiloButton("C", id: "c").frame(width: 80, height: 30)
        }
    }
    #expect(layout.targets.map(\.frame) == [
        CGRect(x: 50, y: 24, width: 60, height: 20),
        CGRect(x: 170, y: 0, width: 40, height: 44),
        CGRect(x: 130, y: 70, width: 80, height: 30)
    ])
}

@Test func scrollMeasuresStackAndClampsToTheLastRow() {
    let layout = SiloLayout(size: CGSize(width: 170, height: 110)) {
        SiloVStack {
            SiloButton("Header", id: "header")
            SiloScrollView("Rows", id: "rows", offset: 999) {
                SiloVStack {
                    for i in 0..<5 {
                        SiloButton("Row", id: String(i))
                    }
                }.padding(horizontal: 10)
            }
        }
    }
    #expect(layout.targets.map(\.id) == ["header", "3", "4", "rows"])
    #expect(layout.targets.map(\.frame) == [
        CGRect(x: 0, y: 0, width: 170, height: 44),
        CGRect(x: 10, y: 44, width: 150, height: 22),
        CGRect(x: 10, y: 66, width: 150, height: 44),
        CGRect(x: 0, y: 44, width: 170, height: 66)
    ])
    #expect(layout.scene.elements.compactMap(\.traceID) == ["button.header"])
    #expect(layout.scene.elements.contains { $0.clip == layout.targets[1].frame })
}

@Test func compactStackUsesAvailableSpaceWithoutOverlapping() {
    let layout = SiloLayout(size: CGSize(width: 124, height: 54)) {
        SiloHStack(spacing: 14) {
            SiloButton("A", id: "a").frame(width: 160)
            SiloButton("B", id: "b").frame(width: 80)
            SiloButton("C", id: "c")
        }.padding(horizontal: 2)
    }
    #expect(layout.targets.map(\.frame) == [
        CGRect(x: 2, y: 5, width: 80, height: 44),
        CGRect(x: 82, y: 5, width: 40, height: 44)
    ])
}

@Test func overlayAndStandaloneModifiersUseLocalBounds() {
    let layout = SiloLayout(size: CGSize(width: 200, height: 100)) {
        SiloPanel(border: nil) {
            SiloShape { .fill($0) }
            SiloButton("Open", id: "open", style: .plain)
        }.frame(width: 140, height: 44).padding(8)
    }
    let rect = CGRect(x: 30, y: 28, width: 140, height: 44)
    #expect(layout.scene.elements.first?.primitive == .fill(rect))
    #expect(layout.targets.first?.frame == rect)
}

@Test func emptyAndOversizedInsetsDoNotEmitInvalidGeometry() {
    let layout = SiloLayout(size: CGSize(width: 100, height: 30)) {
        SiloVStack {}
        SiloHStack {
            SiloButton("A", id: "a").frame(width: 0)
            SiloButton("B", id: "b").padding(60)
            SiloSpacer()
        }
    }
    #expect(layout.scene.elements.isEmpty)
    #expect(layout.targets.isEmpty)
}

@Test func fixedSpacerPreservesRowHeightAndProgressFillsRemainingSpace() {
    let layout = SiloLayout(size: CGSize(width: 200, height: 130)) {
        SiloVStack(spacing: 4) {
            SiloHStack {
                SiloButton("A", id: "a").frame(width: 60)
                SiloSpacer().frame(width: 20)
                SiloProgressBar(0.5)
            }
            SiloPanel {}.frame(height: 28)
            SiloButton("B", id: "b")
        }
    }
    #expect(layout.targets.map(\.frame) == [
        CGRect(x: 0, y: 0, width: 60, height: 44),
        CGRect(x: 0, y: 80, width: 200, height: 44)
    ])
    #expect(layout.scene.elements.contains { $0.primitive == .fill(CGRect(x: 80, y: 19, width: 60, height: 6)) })
    #expect(layout.scene.elements.contains { $0.clip == CGRect(x: 0, y: 48, width: 200, height: 28) })
}
