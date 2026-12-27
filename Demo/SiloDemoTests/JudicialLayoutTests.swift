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
        JudicialScene(directory: directory, log: RecordScroll(count: 0), focus: nil, portrait: nil, width: w).layout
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
    let keypad = JudicialScene(directory: directory, log: log, focus: nil, portrait: nil, width: w).layout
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
    let detail = JudicialScene(directory: directory, log: log, focus: nil, portrait: nil, width: w).layout
    let area = try detail.rect("log")
    #expect(area.midX == w / 2)
    try detail.checkRecordFrame(left: 8, right: w - 8)
    #expect(detail.scene.elements.contains { $0.clip == area })
    #expect(try detail.rect("logDown").maxX == w - 8)
    #expect(try detail.rect("close").maxX + 10 == detail.rect("logUp").minX)
}

@MainActor
@Test func judicialFitsMoreRowsAndKeepsLogGeometryInSync() throws {
    var state = JudicialInteraction(citizens: AppDependencies.bootstrap().citizens)
    state.fit(height: 724)
    #expect(state.directory.capacity == 10)
    state.handle(.activate(id: "file.42-061"))
    for digit in Directory.demoCode { state.handle(.activate(id: "key." + String(digit))) }
    #expect(state.scrollValue("log") == "01–11 / 20")
    let layout = JudicialScene(directory: state.directory, log: state.log, focus: nil, portrait: nil,
                               width: 1008, height: 724).layout
    let area = try layout.rect("log")
    let base = JudicialScene(directory: state.directory, log: state.log, focus: nil, portrait: nil, width: 1008)
    let baseLog = try base.layout.rect("log")
    #expect(area.height - baseLog.height == 120)
    #expect(layout.scene.elements.contains { $0.clip == area })
    state.handle(.activate(id: "logDown"))
    state.fit(height: 604)
    #expect(state.directory.capacity == 8)
    #expect(state.scrollValue("log") == "02–07 / 20")
    state.fit(height: 1100)
    #expect(state.scrollValue("log") == "01–20 / 20")
    let expanded = JudicialScene(directory: state.directory, log: state.log, focus: nil, portrait: nil,
                                 width: 804, height: 1100).layout
    #expect(!expanded.targets.contains { $0.id == "logUp" || $0.id == "logDown" })
}

private extension SiloLayout {
    func checkRecordFrame(left: CGFloat, right: CGFloat) throws {
        let log = try rect("log")
        let center = CGPoint(x: log.midX, y: log.midY)
        let border = try #require(scene.elements.compactMap { element -> CGRect? in
            guard case .outline(let rect, _) = element.primitive, rect.contains(center) else { return nil }
            return rect
        }.first)
        #expect(border.minX == left)
        #expect(border.maxX == right)
        #expect(try border.minY - rect("back").maxY == 12)
        #expect(log.height == 145)
        #expect(log.midX == border.midX)
        #expect(scene.elements.contains { $0.clip == log })
        let portrait = try #require(scene.elements.first { $0.traceID == "portrait" })
        guard case .outline(let photo, _) = portrait.primitive else {
            Issue.record("Missing photo frame")
            return
        }
        #expect(photo.maxX == right)
        #expect(photo.size == RecordLayout.photo.size)
    }

    func rect(_ id: String) throws -> CGRect {
        try #require(targets.first { $0.id == id }).frame
    }
}

@Test func judicialFitsTheWindowAndPreservesCompactLandscape() {
    let phone = JudicialScene.Viewport(window: CGSize(width: 932, height: 350), compactHeight: true)
    #expect(phone.width == 600)
    #expect(phone.height == 604)
    for size in [CGSize(width: 798, height: 1030), CGSize(width: 834, height: 1100),
                 CGSize(width: 1180, height: 720), CGSize(width: 1334, height: 940)] {
        let viewport = JudicialScene.Viewport(window: size, compactHeight: false)
        #expect(viewport.width >= JudicialScene.splitWidth)
        #expect(abs(viewport.width * viewport.scale - (size.width - 30)) < 0.001)
        #expect(abs(viewport.height * viewport.scale - (size.height - 16)) < 0.001)
    }
}

@MainActor
@Test(arguments: [800, 994, 1008])
func judicialKeepsTheListVisibleButInactiveWhileInspectingAFile(width: Int) throws {
    var directory = Directory(citizens: AppDependencies.bootstrap().citizens)
    let edge = CGFloat(width) - JudicialScene.inspectorWidth
    func makeLayout() -> SiloLayout {
        JudicialScene(directory: directory, log: RecordScroll(count: 20), focus: nil,
                      portrait: nil, width: CGFloat(width)).layout
    }
    directory.move(to: 3)
    let person = directory.matches[directory.visible.lowerBound]
    let id = "file." + person.number
    let results = makeLayout()
    let row = try results.rect(id)
    #expect(results.targets.allSatisfy { $0.frame.maxX < edge })
    #expect(try results.rect("records").contains(row))
    #expect(try results.rect("query").maxX + 6 == results.rect("find").minX)

    directory.open(number: person.number)
    let keypad = makeLayout()
    #expect(keypad.targets.allSatisfy { $0.frame.minX >= edge })
    let center = try keypad.rect("key.2").midX
    #expect(abs(center - edge - JudicialScene.inspectorWidth / 2) < 0.001)
    #expect(keypad.scene.elements.contains { element in
        if case .text(let value, let rect, _, _) = element.primitive {
            return value == person.number && row.contains(rect)
        }
        return false
    })
    for digit in Directory.demoCode.compactMap(\.wholeNumberValue) { directory.enter(digit) }
    let detail = makeLayout()
    #expect(detail.targets.allSatisfy { $0.frame.minX >= edge })
    try detail.checkRecordFrame(left: edge + 8, right: CGFloat(width) - 8)
    #expect(try detail.rect("close").maxX + 10 == detail.rect("logUp").minX)
    directory.back()
    #expect(try makeLayout().rect(id) == row)
}
