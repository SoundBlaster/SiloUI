import CoreGraphics
import Testing
import SiloCore

@Test func scenesKeepOrderAndBoundIntensity() {
    var scene = Scene(size: CGSize(width: 64, height: 32))
    let rect = CGRect(origin: .zero, size: scene.size)
    scene.draw(.fill(rect), ink: .background)
    scene.draw(.outline(rect, width: 1), ink: .cyan, intensity: 2)
    scene.draw(.fill(rect), ink: .amber, intensity: -1)
    #expect(scene.elements.count == 2)
    #expect(scene.elements.first?.ink == .background)
    #expect(scene.elements.last?.primitive == .outline(rect, width: 1))
    #expect(scene.elements.last?.intensity == 1)
}

@Test func nestedViewportsPreserveGeometryAndClipAtEveryBoundary() {
    var rows = Scene(size: CGSize(width: 60, height: 120))
    rows.draw(.text("ROW", in: CGRect(x: 4, y: 28, width: 51, height: 18), size: 12, alignment: .leading),
              ink: .highlight, typography: .condensed)
    var panel = Scene(size: CGSize(width: 70, height: 40))
    panel.append(rows, at: CGPoint(x: 5, y: -35))
    var screen = Scene(size: CGSize(width: 100, height: 100))
    screen.append(panel, at: CGPoint(x: 2, y: 65))
    #expect(screen.elements.count == 1)
    #expect(screen.elements.first?.clip == CGRect(x: 7, y: 65, width: 60, height: 35))
    #expect(screen.elements.first?.typography == .condensed)
    #expect(screen.elements.first?.primitive == .text("ROW", in: CGRect(x: 11, y: 58, width: 51, height: 18),
                                                      size: 12, alignment: .leading))
    screen.append(panel, at: CGPoint(x: 1, y: 200))
    #expect(screen.elements.count == 1)
}

@Test func glyphLinesAreBoundedAndLighterOnSmallText() {
    #expect(GlyphLines(strength: -.infinity) == .off)
    #expect(GlyphLines(strength: .nan) == .off)
    #expect(GlyphLines(strength: -1) == .off)
    #expect(GlyphLines(strength: 2).strength == 1)
    #expect(GlyphLines.off.depth(at: 20) == 0)
    let lines = GlyphLines()
    #expect(lines.depth(at: 10) > 0)
    #expect(lines.depth(at: 10) < lines.depth(at: 17))
    #expect(lines.depth(at: 24) < 1)
    #expect(GlyphLines.pitch * 3 == 5)
}
