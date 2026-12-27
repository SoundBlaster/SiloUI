import CitizenRecordFeature
import Foundation
import JudicialFeature
import SiloInteraction

/// The feature owns data and navigation. The host applies requests for keyboard focus.
struct JudicialInteraction {
    var directory: Directory
    private(set) var log = RecordScroll(count: 0)
    private(set) var focusedID: String?
    private var dragOrigin: (id: String, row: Double)?

    init(citizens: [CitizenRecord]) {
        directory = Directory(citizens: citizens)
    }

    func scrollValue(_ id: String) -> String {
        switch id {
        case "log": RecordLayout(scroll: log).rangeLabel
        case "records": "\(directory.visible.lowerBound + 1)–\(directory.visible.upperBound) / \(directory.matches.count)"
        default: ""
        }
    }

    @discardableResult
    mutating func handle(_ event: SiloEvent) -> SiloEventResult {
        switch event {
        case .activate("find"):
            return .focus("query")
        case .activate(let id):
            let page = directory.page
            let menu = directory.menu
            activate(id)
            guard let focusedID, focusedID != "query" else { return .focus(nil) }
            return .focus(destination(after: id, from: page, menu: menu))
        case .focusChanged(let id):
            focusedID = id
            if id == "query" { directory.dismissMenu() }
        case .textChanged("query", let value):
            directory.search(value)
        case .submit("query"):
            return .focus(nil)
        case .adjust(let id, let direction):
            let step = direction == .increment ? 1 : -1
            if id == "log" { log.step(step) }
            if id == "records" { directory.move(to: directory.position.rounded() + Double(step)) }
        case .drag(let id, let value):
            scroll(id, value)
        case .textChanged, .submit:
            break
        }
        return .none
    }

    /// Preserve keyboard context across a screen change. Touch can still dismiss the editor.
    private func destination(after id: String, from page: Directory.Page, menu: Directory.Menu?) -> String? {
        switch (page, directory.page) {
        case (.results, .keypad): return "key.1"
        case (.keypad, .detail): return "log"
        case (.keypad(let person), .results), (.detail(let person), .results):
            return "file." + person.number
        default: break
        }
        switch id {
        case "clear": return "query"
        case "reset": return "levels"
        case "levels" where directory.menu == .band:
            return "option.\(Directory.Band.allCases.firstIndex(of: directory.band) ?? 0)"
        case "order" where directory.menu == .order:
            return "option.\(Directory.Order.allCases.firstIndex(of: directory.order) ?? 0)"
        case "next", "previous":
            return directory.matches[directory.visible].first.map { "file." + $0.number }
        default:
            if let menu, directory.menu == nil { return menu == .band ? "levels" : "order" }
            return id
        }
    }

    private mutating func scroll(_ id: String, _ drag: SiloDrag) {
        guard id == "log" || id == "records" else { return }
        let position = id == "log" ? log.position : directory.position
        if drag.phase == .began { dragOrigin = (id, position) }
        guard let origin = dragOrigin, origin.id == id else { return }
        let track = drag.start.x > drag.frame.maxX - 20
        let translation = drag.translation.height
        var next: Double
        if drag.phase == .cancelled {
            next = position
        } else if id == "log" {
            next = RecordLayout(scroll: log).draggedPosition(from: origin.row, translation: translation, track: track)
        } else {
            let delta = track ? translation * Double(directory.matches.count) / drag.frame.height
                              : -translation / JudicialScene.rowHeight
            next = origin.row + delta
        }
        if drag.phase == .ended || drag.phase == .cancelled {
            dragOrigin = nil
            next.round()
        }
        if id == "log" { log.move(to: next) }
        else { directory.move(to: next) }
    }

    private mutating func activate(_ id: String) {
        switch id {
        case "levels": directory.toggle(.band)
        case "order": directory.toggle(.order)
        case "dismiss": directory.dismissMenu()
        case "clear": directory.search("")
        case "reset": directory.clear()
        case "next", "previous":
            let step = Double(directory.capacity)
            directory.move(to: directory.position + (id == "next" ? step : -step))
        case "back", "close": directory.back()
        case "clearCode": directory.resetEntry()
        case "erase": directory.erase()
        case "logUp": log.step(-1)
        case "logDown": log.step(1)
        default:
            let parts = id.split(separator: ".")
            guard parts.count == 2 else { return }
            if parts[0] == "file" {
                directory.open(number: String(parts[1]))
            } else if let n = Int(parts[1]) {
                if parts[0] == "key" {
                    directory.enter(n)
                    if case let .detail(person) = directory.page { log = RecordScroll(count: person.log.count) }
                } else if parts[0] == "option" {
                    if directory.menu == .band, Directory.Band.allCases.indices.contains(n) {
                        directory.filter(Directory.Band.allCases[n])
                    } else if directory.menu == .order, Directory.Order.allCases.indices.contains(n) {
                        directory.sort(Directory.Order.allCases[n])
                    }
                }
            }
        }
    }
}
