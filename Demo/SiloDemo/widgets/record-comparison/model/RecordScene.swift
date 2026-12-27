import CitizenRecordFeature
import Foundation
import SiloCore

enum RecordScene {
    static func make(_ record: CitizenRecord, layout: RecordLayout, portrait: SceneImage?) -> Scene {
        var scene = identity(record, layout: layout)
        if let portrait {
            scene.draw(.image(portrait, in: layout.photo.insetBy(dx: 1, dy: 1)), ink: .highlight)
        }
        scene.append(entries(record, layout: layout), at: layout.entries.origin)
        return scene
    }

    /// Only the range label changes when the log scrolls.
    private static func identity(_ record: CitizenRecord, layout: RecordLayout) -> Scene {
        var scene = Scene(size: layout.size)
        scene.draw(.fill(CGRect(origin: .zero, size: scene.size)), ink: .background)
        let frame = layout.frame
        let photo = layout.photo
        let column = (frame.minX + photo.minX) / 2 + 9
        let levelX = photo.minX - 59
        let idX = photo.minX - 116
        scene.draw(.outline(frame, width: 0.8), ink: .phosphor, intensity: 0.55)
        let titleBar = CGRect(x: frame.minX, y: frame.minY, width: photo.minX - frame.minX, height: 17)
        scene.draw(.fill(titleBar), ink: .phosphor, intensity: 0.87)
        scene.draw(.text("CITIZEN RECORD", in: CGRect(x: 15, y: 4, width: idX - 15, height: 17),
                         size: 12, alignment: .leading), ink: .background)
        scene.draw(.text("ID " + record.number, in: CGRect(x: idX, y: 4, width: 106, height: 17),
                         size: 12, alignment: .trailing), ink: .background)
        scene.draw(.outline(photo, width: 1.3), ink: .cyan, intensity: 0.9, traceID: "portrait")

        func field(_ label: String, _ value: String, x: CGFloat, y: CGFloat, width: CGFloat) {
            scene.draw(.text(label, in: CGRect(x: x, y: y, width: width, height: 12),
                             size: 10, alignment: .leading), ink: .phosphor, intensity: 0.82)
            scene.draw(.text(value.uppercased(), in: CGRect(x: x, y: y + 10, width: width, height: 21),
                             size: 17, alignment: .leading), ink: .highlight)
        }
        field("SURNAME", record.familyName, x: 15, y: 22, width: column - 27)
        field("GIVEN NAME", record.givenName, x: column, y: 22, width: photo.minX - column - 12)
        field("OCCUPATION", record.occupation, x: 15, y: 55, width: levelX - 26)
        field("LEVEL", String(record.level), x: levelX, y: 55, width: 48)
        scene.draw(.path([CGPoint(x: 15, y: 54), CGPoint(x: photo.minX - 10, y: 54)], width: 0.7),
                   ink: .phosphor, intensity: 0.62, traceID: "name.rule")
        scene.draw(.fill(CGRect(x: frame.minX, y: 88, width: frame.width, height: 19)), ink: .phosphor, intensity: 0.13)
        scene.draw(.path([CGPoint(x: frame.minX, y: 88), CGPoint(x: frame.maxX, y: 88)], width: 0.9),
                   ink: .phosphor, intensity: 0.65, traceID: "log.rule")
        scene.draw(.text("SERVICE LOG", in: CGRect(x: 15, y: 88, width: 100, height: 19),
                         size: 12, alignment: .leading), ink: .phosphor)
        let range = CGRect(x: frame.maxX - 105, y: 88, width: 95, height: 19)
        scene.draw(.hatch(CGRect(x: 99, y: 94, width: range.minX - 99 - 4, height: 7), spacing: 4),
                   ink: .phosphor, intensity: 0.52)
        scene.draw(.text(layout.rangeLabel, in: range, size: 11, alignment: .trailing),
                   ink: .phosphor, typography: .terminal)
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
            let text = CGRect(x: 78, y: y, width: scene.size.width - 100, height: height)
            scene.draw(.text(entry.date, in: date, size: compact ? 12 : 14, alignment: .leading),
                       ink: .phosphor, intensity: 0.9)
            scene.draw(.fill(CGRect(x: 65, y: date.midY - 1, width: 2, height: 2)), ink: .phosphor)
            scene.draw(.text(entry.note, in: text, size: compact ? 15 : 18, alignment: .leading),
                       ink: .highlight)
        }
        guard layout.scroll.limit > 0 else { return scene }
        scene.draw(.hatch(CGRect(x: layout.thumb.minX - 1, y: 0, width: 5, height: scene.size.height), spacing: 4),
                   ink: .phosphor, intensity: 0.7)
        scene.draw(.fill(layout.thumb), ink: .phosphor)
        return scene
    }
}
