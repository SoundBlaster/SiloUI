import CitizenRecordFeature
import Foundation

/// Local, fictional records. The keypad is a UI demonstration, never an authorization check.
public struct Directory: Sendable {
    public enum Page: Equatable, Sendable {
        case results
        case keypad(CitizenRecord)
        case detail(CitizenRecord)
    }

    public enum Band: String, CaseIterable, Sendable {
        case all = "ALL LEVELS"
        case upper = "001–048"
        case middle = "049–096"
        case lower = "097–144"

        func contains(_ level: Int) -> Bool {
            switch self {
            case .all: true
            case .upper: (1...48).contains(level)
            case .middle: (49...96).contains(level)
            case .lower: (97...144).contains(level)
            }
        }
    }

    public enum Order: String, CaseIterable, Sendable {
        case index = "FILE NO."
        case name = "SURNAME"
        case level = "LEVEL"
    }

    public enum Menu: Sendable { case band, order }
    public static let demoCode = "142061"
    private var pageSize = 8
    public var capacity: Int { pageSize - (menu == nil ? 0 : 4) }
    public let citizens: [CitizenRecord]
    public private(set) var page = Page.results
    public private(set) var matches: [CitizenRecord]
    public private(set) var query = ""
    public private(set) var order = Order.index
    public private(set) var band = Band.all
    public private(set) var menu: Menu?
    public private(set) var position: Double = 0
    public private(set) var digits = ""
    public private(set) var rejected = false

    public init(citizens: [CitizenRecord]) {
        self.citizens = citizens
        self.matches = citizens
        refresh()
    }

    public var limit: Double { Double(max(0, matches.count - capacity)) }

    public var visible: Range<Int> {
        Int(position)..<min(matches.count, Int(ceil(position)) + capacity)
    }

    /// The menu occupies four rows. Keep the inspected file visible across window resizes.
    public mutating func setPageSize(_ rows: Int) {
        pageSize = max(5, rows)
        move(to: position)
        switch page {
        case .results: break
        case let .keypad(person), let .detail(person):
            if let index = matches.firstIndex(where: { $0.number == person.number }) {
                move(to: min(Double(index), max(position, Double(index + 1 - capacity))))
            }
        }
    }

    public mutating func move(to row: Double) {
        guard row.isFinite else { return }
        position = min(limit, max(0, row))
    }

    public mutating func search(_ text: String) {
        query = String(text.prefix(32))
        refresh()
    }

    public mutating func toggle(_ next: Menu) {
        if menu == next { dismissMenu() } else { menu = next }
    }

    public mutating func dismissMenu() {
        menu = nil
        move(to: position)
    }

    public mutating func filter(_ value: Band) {
        band = value
        refresh()
    }

    public mutating func sort(_ value: Order) {
        order = value
        refresh()
    }

    public mutating func clear() {
        query = ""
        band = .all
        refresh()
    }

    private mutating func refresh() {
        position = 0
        menu = nil
        let terms = query.lowercased().split(whereSeparator: { $0.isWhitespace })
        matches = citizens.filter { person in
            guard band.contains(person.level) else { return false }
            let key = "\(person.givenName) \(person.familyName) \(person.occupation) \(person.number) \(person.level)"
                .lowercased()
            return terms.allSatisfy { key.contains($0) }
        }.sorted { lhs, rhs in
            switch order {
            case .name where lhs.familyName != rhs.familyName: return lhs.familyName < rhs.familyName
            case .level where lhs.level != rhs.level: return lhs.level < rhs.level
            default: return lhs.number < rhs.number
            }
        }
    }

    public mutating func open(number: String) {
        guard page == .results, let person = matches.first(where: { $0.number == number }) else { return }
        dismissMenu()
        resetEntry()
        page = .keypad(person)
    }

    public mutating func enter(_ digit: Int) {
        guard case let .keypad(person) = page, (0...9).contains(digit) else { return }
        rejected = false
        digits += String(digit)
        if digits.count == Self.demoCode.count {
            if digits == Self.demoCode { page = .detail(person) } else { rejected = true }
            digits = ""
        }
    }

    public mutating func erase() {
        if !digits.isEmpty { digits.removeLast() }
        rejected = false
    }

    public mutating func resetEntry() {
        rejected = false
        digits = ""
    }

    public mutating func back() {
        page = .results
        resetEntry()
    }
}
