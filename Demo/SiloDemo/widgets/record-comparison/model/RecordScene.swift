import CitizenRecordFeature
import Foundation
import SiloCore

enum RecordScene {
    static func make(_ record: CitizenRecord, layout: RecordLayout, portrait: SceneImage?) -> Scene {
        var scene = identity(record, size: layout.size)
        if let portrait {
            scene.draw(.image(portrait, in: RecordLayout.photo.insetBy(dx: 1, dy: 1)), ink: .highlight)
        }
        scene.draw(.text(layout.rangeLabel, in: CGRect(x: 250, y: 88, width: 95, height: 19),
                         size: 11, alignment: .trailing), ink: .phosphor, typography: .terminal)
        scene.append(entries(record, layout: layout), at: layout.entries.origin)
        return scene
    }

    /// Fixed lines and fields never depend on the position of the log.
    static func identity(_ record: CitizenRecord, size: CGSize = RecordLayout.size) -> Scene {
        var scene = Scene(size: size)
        scene.draw(.fill(CGRect(origin: .zero, size: scene.size)), ink: .background)
        let frame = CGRect(x: 5, y: 4, width: 350, height: size.height - 9)
        scene.draw(.outline(frame, width: 0.8), ink: .phosphor, intensity: 0.55)
        scene.draw(.fill(CGRect(x: 5, y: 4, width: 266, height: 17)), ink: .phosphor, intensity: 0.87)
        scene.draw(.text("CITIZEN RECORD", in: CGRect(x: 15, y: 4, width: 140, height: 17),
                         size: 12, alignment: .leading), ink: .background)
        scene.draw(.text("ID " + record.number, in: CGRect(x: 155, y: 4, width: 106, height: 17),
                         size: 12, alignment: .trailing), ink: .background)
        scene.draw(.outline(RecordLayout.photo, width: 1.3), ink: .cyan, intensity: 0.9, traceID: "portrait")

        func field(_ label: String, _ value: String, x: CGFloat, y: CGFloat, width: CGFloat) {
            scene.draw(.text(label, in: CGRect(x: x, y: y, width: width, height: 12),
                             size: 10, alignment: .leading), ink: .phosphor, intensity: 0.82)
            scene.draw(.text(value.uppercased(), in: CGRect(x: x, y: y + 10, width: width, height: 21),
                             size: 17, alignment: .leading), ink: .highlight)
        }
        field("SURNAME", record.familyName, x: 15, y: 22, width: 120)
        field("GIVEN NAME", record.givenName, x: 147, y: 22, width: 112)
        field("OCCUPATION", record.occupation, x: 15, y: 55, width: 186)
        field("LEVEL", String(record.level), x: 212, y: 55, width: 48)
        scene.draw(.path([CGPoint(x: 15, y: 54), CGPoint(x: 261, y: 54)], width: 0.7),
                   ink: .phosphor, intensity: 0.62, traceID: "name.rule")
        scene.draw(.fill(CGRect(x: 5, y: 88, width: 350, height: 19)), ink: .phosphor, intensity: 0.13)
        scene.draw(.path([CGPoint(x: 5, y: 88), CGPoint(x: 355, y: 88)], width: 0.9),
                   ink: .phosphor, intensity: 0.65, traceID: "log.rule")
        scene.draw(.text("SERVICE LOG", in: CGRect(x: 15, y: 88, width: 100, height: 19),
                         size: 12, alignment: .leading), ink: .phosphor)
        scene.draw(.hatch(CGRect(x: 99, y: 94, width: 147, height: 7), spacing: 4),
                   ink: .phosphor, intensity: 0.52)
        return scene
    }

    /// Emit only rows that intersect the viewport, including the two partial edge rows.
    static func entries(_ record: CitizenRecord, layout: RecordLayout) -> Scene {
        var scene = Scene(size: layout.entries.size)
        let height = layout.rowHeight
        let compact = layout.scroll.density == .compact
        for index in layout.scroll.visible {
            let entry = record.log[index]
            let y = layout.rowY(index)
            let date = CGRect(x: 15, y: y, width: 50, height: height)
            let text = CGRect(x: 78, y: y, width: 260, height: height)
            scene.draw(.text(entry.date, in: date, size: compact ? 12 : 14, alignment: .leading),
                       ink: .phosphor, intensity: 0.9)
            scene.draw(.fill(CGRect(x: 65, y: date.midY - 1, width: 2, height: 2)), ink: .phosphor)
            scene.draw(.text(entry.note, in: text, size: compact ? 15 : 18, alignment: .leading),
                       ink: .highlight)
        }
        guard layout.scroll.limit > 0 else { return scene }
        scene.draw(.hatch(CGRect(x: 346, y: 0, width: 5, height: scene.size.height), spacing: 4),
                   ink: .phosphor, intensity: 0.7)
        scene.draw(.fill(layout.thumb), ink: .phosphor)
        return scene
    }
}
