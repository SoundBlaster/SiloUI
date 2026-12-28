import Foundation

/// Transient navigation. A host commits the highlighted source index only on acceptance.
public struct SiloSelectState: Sendable {
    public let options: [String]
    public let selected: Int?
    public private(set) var matches: [Int]
    public private(set) var cursor: Int
    public private(set) var query = ""
    public var highlighted: Int? { matches.indices.contains(cursor) ? matches[cursor] : nil }

    public init(options: [String], selected: Int?) {
        self.options = options
        self.selected = selected.flatMap { options.indices.contains($0) ? $0 : nil }
        matches = Array(options.indices)
        cursor = self.selected ?? 0
    }

    public mutating func search(_ text: String) {
        query = text
        let term = text.trimmingCharacters(in: .whitespacesAndNewlines)
        matches = options.indices.filter { term.isEmpty || options[$0].localizedStandardContains(term) }
        cursor = selected.flatMap { matches.firstIndex(of: $0) } ?? 0
    }

    public mutating func move(by delta: Int) {
        cursor += min(max(-cursor, delta), max(0, matches.count - 1 - cursor))
    }
}
