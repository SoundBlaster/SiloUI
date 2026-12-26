import CitizenRecordFeature
import Foundation
import JudicialFeature
import SiloComponents
import SiloCore

struct JudicialScene {
    static let size = CGSize(width: 360, height: 604)
    static let rowHeight: CGFloat = 43
    let directory: Directory
    let log: RecordScroll
    let editing: Bool
    let portrait: SceneImage?

    var layout: SiloLayout {
        SiloLayout(size: Self.size) {
            SiloShape(.fill(CGRect(origin: .zero, size: Self.size)), ink: .background)
            header
            switch directory.page {
            case .results: results
            case let .keypad(person): keypad(person)
            case let .detail(person): detail(person)
            }
            SiloShape(.fill(box(4, 598, 352, 3)), intensity: 0.77)
        }
    }

    private var header: some SiloComponent {
        SiloPanel(box(4, 3, 352, 58), border: nil) {
            SiloShape(.fill(box(0, 0, 352, 3)), intensity: 0.92)
            // A balanced scale with a stepped plinth.
            SiloShape(.path([.init(x: 7, y: 20), .init(x: 37, y: 20)], width: 1.6))
            SiloShape(.path([.init(x: 22, y: 15), .init(x: 22, y: 42)], width: 1.8))
            SiloShape(.fill(box(14, 41, 16, 2)))
            for x in [12.0, 32.0] {
                SiloShape(.path([.init(x: x, y: 20), .init(x: x - 6, y: 32),
                                 .init(x: x + 6, y: 32), .init(x: x, y: 20)], width: 1))
                SiloShape(.fill(box(x - 4, 33, 8, 2)))
            }
            SiloText("JUDICIAL", in: box(48, 9, 124, 40), size: 26, ink: .phosphor)
            SiloText("CITIZEN REGISTRY", in: box(175, 9, 169, 20), size: 13, alignment: .trailing)
            SiloText("ARCHIVE  /  04", in: box(175, 28, 169, 18), size: 11, ink: .cyan,
                     alignment: .trailing, font: .terminal)
            SiloShape(.fill(box(0, 54, 352, 1)), intensity: 0.6)
        }
    }

    private var results: some SiloComponent {
        let total = directory.matches.count
        let open = directory.menu != nil
        let height = CGFloat(directory.capacity) * Self.rowHeight
        let start: CGFloat = open ? 373 : 201
        let first = total == 0 ? 0 : directory.visible.lowerBound + 1
        let last = directory.visible.upperBound
        return SiloPanel(box(0, 0, 360, 604), border: nil) {
            SiloTextField("Name, file no. or occupation", id: "query", value: directory.query,
                          in: box(8, 69, 290, 43), focused: editing)
            if directory.query.isEmpty && !editing {
                SiloButton("", id: "find", in: box(304, 69, 48, 43), label: "Search", ink: .cyan)
                SiloShape(.path((0...20).map { i in
                    let t = .pi * Double(i) / 10
                    return CGPoint(x: 325 + 7 * cos(t), y: 88 + 7 * sin(t))
                }, width: 1.6), ink: .cyan, traceID: "search.lens")
                SiloShape(.path([.init(x: 330, y: 93), .init(x: 337, y: 100)], width: 2),
                          ink: .cyan, traceID: "search.handle")
            } else {
                SiloButton("×", id: "clear", in: box(304, 69, 48, 43), label: "Clear search", ink: .cyan, size: 24)
            }
            menuButton(directory.band.rawValue, id: "levels", x: 8, menu: .band)
            menuButton("SORT  /  " + directory.order.rawValue, id: "order", x: 184, menu: .order)
            if let menu = directory.menu { choices(menu) }
            SiloShape(.fill(box(8, start - 27, 344, 26)), intensity: 0.81)
            SiloText("FILE NO.", in: box(16, start - 27, 65, 26), size: 12, ink: .background)
            SiloText("NAME  /  ASSIGNMENT", in: box(89, start - 27, 165, 26), size: 12, ink: .background)
            SiloText("LEVEL", in: box(259, start - 27, 50, 26), size: 12, ink: .background, alignment: .trailing)
            if total == 0 {
                SiloText("NO MATCHING RECORDS", in: box(15, start + 30, 330, 30), size: 17, alignment: .center)
                SiloButton("RESET FILTERS", id: "reset", in: box(96, start + 77, 168, 44))
            } else {
                SiloScrollView("Citizen records", id: "records", in: box(8, start, 344, height),
                               height: CGFloat(total) * Self.rowHeight, offset: directory.position * Self.rowHeight) {
                    for index in directory.visible {
                        row(directory.matches[index], y: CGFloat(index) * Self.rowHeight)
                    }
                }
            }
            SiloShape(.fill(box(8, 545, 344, 1)), intensity: 0.54)
            SiloText(String(format: "%02d–%02d / %02d", first, last, total),
                     in: box(12, 553, 116, 34), size: 14, ink: .phosphor, font: .terminal)
            SiloProgressBar(Double(last) / Double(max(1, total)), in: box(132, 567, 82, 6))
            if directory.position > 0 {
                SiloButton("‹  PREV", id: "previous", in: box(224, 550, 62, 42), style: .plain)
            }
            if last < total {
                SiloButton("NEXT  ›", id: "next", in: box(290, 550, 62, 42), style: .plain)
            }
        }
    }

    private func menuButton(_ title: String, id: String, x: CGFloat, menu: Directory.Menu) -> some SiloComponent {
        let active = directory.menu == menu
        let dy: CGFloat = active ? -4 : 4
        return SiloPanel(box(x, 119, 168, 44), border: nil) {
            SiloButton("", id: id, in: box(1, 1, 166, 42), label: title,
                       style: active ? .filled : .outline)
            SiloText(title, in: box(11, 2, 130, 40), size: 14, ink: active ? .background : .phosphor)
            SiloShape(.path([.init(x: 142, y: 22 - dy / 2), .init(x: 148, y: 22 + dy / 2),
                             .init(x: 154, y: 22 - dy / 2)], width: 1.5), ink: active ? .background : .phosphor)
        }
    }

    private func choices(_ menu: Directory.Menu) -> some SiloComponent {
        let options = menu == .band ? Directory.Band.allCases.map(\.rawValue) : Directory.Order.allCases.map(\.rawValue)
        let active = menu == .band ? directory.band.rawValue : directory.order.rawValue
        let x: CGFloat = menu == .band ? 8 : 184
        return SiloPanel(box(0, 164, 360, 180), border: nil) {
            SiloShape(.hatch(box(8, 4, 344, 168), spacing: 5), ink: .cyan, intensity: 0.16)
            for (index, value) in options.enumerated() {
                let y = CGFloat(index) * 43 + 1
                SiloShape(.fill(box(x, y, 168, 42)), ink: .background)
                SiloButton(value, id: "option.\(index)", in: box(x, y, 168, 42),
                           style: value == active ? .filled : .outline, ink: .cyan)
            }
            SiloButton("CLOSE", id: "dismiss", in: box(360 - x - 152, 66, 136, 44), style: .plain)
        }
    }

    private func row(_ person: CitizenRecord, y: CGFloat) -> some SiloComponent {
        let name = person.givenName + " " + person.familyName
        return SiloPanel(box(0, y, 333, Self.rowHeight), border: nil) {
            SiloButton("", id: "file." + person.number, in: box(0, 0, 333, Self.rowHeight),
                       label: "\(name), \(person.occupation), level \(person.level), file \(person.number)", style: .plain)
            SiloText(person.number, in: box(8, 0, 66, 43), size: 13, ink: .phosphor, font: .terminal)
            SiloText(name.uppercased(), in: box(81, 2, 164, 22), size: 16)
            SiloText(person.occupation, in: box(81, 22, 164, 18), size: 13, ink: .cyan, intensity: 0.88)
            SiloText(String(format: "%03d", person.level), in: box(251, 0, 50, 43), size: 14,
                     alignment: .trailing, font: .terminal)
            SiloShape(.path([.init(x: 315, y: 17), .init(x: 320, y: 22), .init(x: 315, y: 27)], width: 1.3),
                      ink: .phosphor, intensity: 0.82)
            SiloShape(.fill(box(0, 42, 330, 0.7)), intensity: 0.24)
        }
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: x, y: y, width: w, height: h)
    }
}
