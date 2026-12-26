import CitizenRecordFeature
import Foundation
import JudicialFeature
import SiloComponents
import Testing
@testable import SiloDemo

@MainActor
@Test(arguments: [360, 390, 431, 600])
func judicialReflowsControlsAndKeepsScrollAnchors(width: Int) throws {
    let w = CGFloat(width)
    var directory = Directory(citizens: AppDependencies.bootstrap().citizens)
    func makeLayout() -> SiloLayout {
        JudicialScene(directory: directory, log: RecordScroll(count: 0), editing: false, portrait: nil, width: w).layout
    }
    let results = makeLayout()
    let field = try results.rect("query")
    let find = try results.rect("find")
    #expect(field.minX == 8)
    #expect(field.maxX + 6 == find.minX)
    #expect(find == CGRect(x: w - 56, y: 69, width: 48, height: 43))
    let levels = try results.rect("levels")
    let order = try results.rect("order")
    #expect(levels.width == order.width)
    #expect(levels.maxX + 8 == order.minX)
    let viewport = try results.rect("records")
    #expect(viewport == CGRect(x: 8, y: 201, width: w - 16, height: 344))
    for menu in [Directory.Menu.band, .order] {
        directory.toggle(menu)
        let layout = makeLayout()
        let option = try layout.rect("option.0")
        let selected = menu == .band ? levels : order
        #expect(option.minX == selected.minX)
        #expect(option.width == selected.width)
        let short = try layout.rect("records")
        #expect(short.height == viewport.height / 2)
        #expect(short.maxY == viewport.maxY)
        #expect(layout.targets.filter { $0.id.hasPrefix("file.") }.count == 4)
    }
    directory.dismissMenu()
    directory.move(to: 5.25)
    let moved = makeLayout()
    let rows = moved.targets.filter { $0.id.hasPrefix("file.") }
    #expect(rows.count == 9)
    #expect(rows.first?.frame.height == JudicialScene.rowHeight * 0.75)
    #expect(rows.last?.frame.height == JudicialScene.rowHeight * 0.25)
    #expect(rows.allSatisfy { viewport.contains($0.frame) && $0.frame.maxX == viewport.maxX - 11 })
    #expect(moved.scene.elements.compactMap(\.traceID) == results.scene.elements.compactMap(\.traceID))
    directory.search("No match for this name")
    let empty = makeLayout()
    #expect(try empty.rect("reset").midX == w / 2)
    #expect(!empty.targets.contains { $0.role == .scroll })
}

@MainActor
@Test(arguments: [360, 390, 431, 600])
func keypadAndDossierShareTheSurfaceCenter(width: Int) throws {
    var directory = Directory(citizens: AppDependencies.bootstrap().citizens)
    let person = try #require(directory.matches.first)
    directory.open(number: person.number)
    let w = CGFloat(width)
    let log = RecordScroll(count: person.log.count)
    let keypad = JudicialScene(directory: directory, log: log, editing: false, portrait: nil, width: w).layout
    let first = try keypad.rect("key.1")
    let middle = try keypad.rect("key.2")
    let last = try keypad.rect("key.3")
    #expect(first.minX == 31)
    #expect(abs(first.maxX + 8 - middle.minX) < 0.001)
    #expect(abs(middle.midX - w / 2) < 0.001)
    #expect(abs(last.maxX - (w - 31)) < 0.001)
    #expect(try keypad.rect("key.0").midX == middle.midX)
    #expect(keypad.scene.elements.compactMap(\.traceID).filter { $0.hasPrefix("slot.") }.count == 6)
    for digit in Directory.demoCode.compactMap(\.wholeNumberValue) { directory.enter(digit) }
    let detail = JudicialScene(directory: directory, log: log, editing: false, portrait: nil, width: w).layout
    let area = try detail.rect("log")
    #expect(area.midX == w / 2)
    #expect(area.size == RecordLayout.entries.size)
    #expect(detail.scene.elements.contains { $0.clip == area })
    #expect(try detail.rect("logDown").maxX == w - 8)
    #expect(try detail.rect("close").maxX + 10 == detail.rect("logUp").minX)
}

private extension SiloLayout {
    func rect(_ id: String) throws -> CGRect {
        try #require(targets.first { $0.id == id }).frame
    }
}
