import CitizenRecordFeature
import Foundation
import JudicialFeature
import SiloInteraction

/// The feature owns data and navigation. The host applies requests for keyboard focus.
struct JudicialInteraction {
    var directory: Directory
    private(set) var log = RecordScroll(count: 0)
    private(set) var focusedID: String?
    private(set) var pressedID: String?
    private(set) var deceleration: Deceleration?
    private var dragOrigin: (id: String, row: Double)?
    private var extraHeight: CGFloat = 0

    mutating func fit(height: CGFloat) {
        let extra = max(0, height - JudicialScene.baseHeight)
        guard extra != extraHeight else { return }
        stopScrolling()
        dragOrigin = nil
        extraHeight = extra
        directory.setPageSize(8 + Int(extra / JudicialScene.rowHeight))
        log.setCapacity(logCapacity)
    }

    private var logCapacity: Int {
        min(max(6, log.count), 6 + Int(extraHeight / 24))
    }
    private var recordLayout: RecordLayout { RecordLayout(scroll: log, extraHeight: extraHeight) }

    struct Deceleration: Equatable {
        let id: String
        let motion: SiloRowDeceleration
    }

    init(citizens: [CitizenRecord]) {
        directory = Directory(citizens: citizens)
    }

    func scrollValue(_ id: String) -> String {
        switch id {
        case "log": recordLayout.rangeLabel
        case "records": "\(directory.visible.lowerBound + 1)–\(directory.visible.upperBound) / \(directory.matches.count)"
        default: ""
        }
    }

    @discardableResult
    mutating func handle(_ event: SiloEvent, allowsInertia: Bool = true) -> SiloEventResult {
        switch event {
        case .pressChanged(let id):
            if id != nil { stopScrolling() }
            pressedID = id
        case .interruptScroll(let id):
            if deceleration?.id == id { stopScrolling() }
        case .drag(let id, let value):
            pressedID = nil
            scroll(id, value, allowsInertia: allowsInertia)
        case .activate(let id):
            stopScrolling()
            pressedID = nil
            if id == "find" { return .focus("query") }
            let page = directory.page
            let menu = directory.menu
            activate(id)
            guard let focusedID, focusedID != "query" else { return .focus(nil) }
            return .focus(destination(after: id, from: page, menu: menu))
        case .focusChanged(let id):
            // Recycling a row during a flick can release its keyboard focus.
            if id != nil { stopScrolling() }
            focusedID = id
            if id == "query" { directory.dismissMenu() }
        case .textChanged("query", let value):
            stopScrolling()
            directory.search(value)
        case .submit("query"):
            return .focus(nil)
        case .adjust(let id, let direction):
            stopScrolling()
            let step = direction == .increment ? 1 : -1
            if id == "log" { log.step(step) }
            if id == "records" { directory.move(to: directory.position.rounded() + Double(step)) }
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

    mutating func advanceScroll(elapsed: TimeInterval) {
        guard let deceleration else { return }
        let motion = deceleration.motion
        move(deceleration.id, to: motion.position(at: elapsed))
        if elapsed >= motion.duration { self.deceleration = nil }
    }

    mutating func stopScrolling() {
        guard let id = deceleration?.id else { return }
        deceleration = nil
        move(id, to: (id == "log" ? log.position : directory.position).rounded())
    }

    private mutating func move(_ id: String, to position: Double) {
        if id == "log" { log.move(to: position) }
        else { directory.move(to: position) }
    }

    private mutating func scroll(_ id: String, _ drag: SiloDrag, allowsInertia: Bool) {
        guard id == "log" || id == "records" else { return }
        let position = id == "log" ? log.position : directory.position
        if drag.phase == .began {
            deceleration = nil
            dragOrigin = (id, position)
        }
        guard let origin = dragOrigin, origin.id == id else { return }
        let track = drag.start.x > drag.frame.maxX - 20
        let translation = drag.translation.height
        let next: Double
        if drag.phase == .cancelled {
            next = position
        } else if id == "log" {
            next = recordLayout.draggedPosition(from: origin.row, translation: translation, track: track)
        } else {
            let delta = track ? translation * Double(directory.matches.count) / drag.frame.height
                              : -translation / JudicialScene.rowHeight
            next = origin.row + delta
        }
        move(id, to: next)
        guard drag.phase == .ended || drag.phase == .cancelled else { return }
        dragOrigin = nil

        let row = id == "log" ? log.position : directory.position
        let height = id == "log" ? recordLayout.rowHeight : JudicialScene.rowHeight
        let limit = id == "log" ? log.limit : directory.limit
        if drag.phase == .ended, allowsInertia, !track,
           let motion = SiloRowDeceleration(position: row, velocity: -drag.velocity.height / height, limit: limit) {
            deceleration = Deceleration(id: id, motion: motion)
        } else {
            move(id, to: row.rounded())
        }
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
                    if case let .detail(person) = directory.page {
                        log = RecordScroll(count: person.log.count)
                        log.setCapacity(logCapacity)
                    }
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
