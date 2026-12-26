import CoreText
import UIKit
@testable import SiloZeroKit
import CitizenRecordFeature
import MessagePreviewFeature
import SiloCore
import Testing
@testable import SiloDemo

@Test func pilotCheckmarkStaysAlignedWhenStatusChanges() throws {
    let active = PilotScene.make(open: true).elements
    let standby = PilotScene.make(open: false).elements
    let mark = try #require(active.first { $0.traceID == "status" })
    let other = try #require(standby.first { $0.traceID == "status" })
    #expect(mark.primitive == other.primitive)
    #expect(mark.ink != other.ink)
    let row = try #require(active.compactMap { element -> CGRect? in
        guard case let .text(text, rect, _, _) = element.primitive, text.hasPrefix("STATUS") else { return nil }
        return rect
    }.first)
    guard case let .path(points, _) = mark.primitive,
          case let .outline(panel, _) = active.first(where: { $0.traceID == "panel" })?.primitive else {
        Issue.record("Missing Pilot panel or checkmark")
        return
    }
    let path = CGMutablePath()
    path.addLines(between: points)
    let bounds = path.boundingBoxOfPath
    #expect(bounds.midY == row.midY)
    #expect(panel.maxX - bounds.maxX == row.minX - panel.minX)
    #expect(bounds.minX > row.maxX)
}

@MainActor
@Test func dragUsesLogCoordinatesAndOnlyDrawsVisibleRows() {
    let record = AppDependencies.bootstrap().record
    var scroll = RecordScroll(count: record.log.count)
    let layout = RecordLayout(scroll: scroll)
    #expect(layout.draggedPosition(from: 0, translation: -layout.rowHeight, track: false) == 1)
    #expect(layout.draggedPosition(from: 0, translation: 57, track: true) == 10)
    scroll.move(to: 8.5)
    let shifted = RecordLayout(scroll: scroll)
    let halfRow = Double(layout.rowHeight) * 0.5
    #expect(abs(Double(shifted.rowY(8)) + halfRow) < 0.0001)
    #expect(abs(Double(shifted.rowY(9)) - halfRow) < 0.0001)
    let text = RecordScene.entries(record, layout: shifted).elements.compactMap { element -> String? in
        if case let .text(value, _, _, _) = element.primitive { return value }
        return nil
    }
    #expect(text == record.log[8...14].flatMap { [$0.date, $0.note] })
    #expect(shifted.thumb.height == layout.thumb.height)
}

@MainActor
@Test func compareFrozenFrames() {
    let model = ComparisonModel(message: AppDependencies.bootstrap().message)
    let full = PanelGeometry(frame: model.preview.frame)
    let scene = MessageScene.make(model.preview.frame)
    model.seek(to: 0)
    let closed = PanelGeometry(frame: model.preview.frame)
    #expect(full.panel.midY == closed.panel.midY)
    #expect(full.header.size == closed.header.size)
    model.seek(to: MessagePreview.panelStop)
    let panel = model.preview.frame
    #expect(PanelGeometry(frame: panel).panel == full.panel)
    #expect(MessageScene.make(panel).elements.count < scene.elements.count)
    let corners = scene.elements.filter { $0.traceID != nil }
    #expect(corners.count == 4)
    #expect(corners == MessageScene.make(panel).elements.filter { $0.traceID != nil })
    model.setInstant(true)
    #expect(MessageScene.make(model.preview.frame) == scene)
    model.togglePanel()
    #expect(model.preview.progress == 0)
    #expect(!model.running)
}

@MainActor
@Test func recordKeepsOneOuterFrameAndOneClippedLog() throws {
    let record = AppDependencies.bootstrap().record
    let photo = try #require(RecordPortrait.mara)
    var scroll = RecordScroll(count: record.log.count)
    scroll.move(to: 6.5)
    let layout = RecordLayout(scroll: scroll)
    let scene = RecordScene.make(record, layout: layout, portrait: photo)
    #expect(scene.elements.compactMap(\.traceID) == ["portrait", "name.rule", "log.rule"])
    let rows = scene.elements.filter { $0.clip == RecordLayout.entries }
    #expect(rows.allSatisfy { $0.traceID == nil })
    #expect(rows.count == scroll.visible.count * 3 + 2)
    #expect(!rows.contains { $0.ink == .background })
    #expect(scene.elements.contains { $0.primitive == .image(photo, in: RecordLayout.photo.insetBy(dx: 1, dy: 1)) })
    #expect(scene.elements.filter { $0.typography == .terminal }.count == 1)
    let fixed = scene.elements.filter { $0.clip != RecordLayout.entries && $0.typography != .terminal }
    scroll.step(1)
    let next = RecordScene.make(record, layout: RecordLayout(scroll: scroll), portrait: photo)
    #expect(fixed == next.elements.filter { $0.clip != RecordLayout.entries && $0.typography != .terminal })
}

@MainActor
@Test func condensedFontMatchesSystemWidth() {
    for size: CGFloat in [10, 12, 15, 17, 22] {
        let desired = UIFont.systemFont(ofSize: size, weight: .medium, width: .condensed)
        let resolved = SiloMetalSurface.resolvedCondensedFont(at: size)
        func advance(_ font: CTFont) -> Double {
            let line = CTLineCreateWithAttributedString(
                NSAttributedString(string: "MECHANICAL ENGINEER  12", attributes: [.font: font])
            )
            return CTLineGetTypographicBounds(line, nil, nil, nil)
        }
        #expect(abs(advance(desired) - advance(resolved)) < 0.5)
    }
}

@Test func appBundleOptsIntoProMotion() {
    // A build setting named INFOPLIST_KEY_… can exist without a corresponding key in the built app.
    #expect(Bundle.main.object(forInfoDictionaryKey: "CADisableMinimumFrameDurationOnPhone") as? Bool == true)
}
