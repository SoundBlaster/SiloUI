/// One position for both displays, in rows. Dragging and deceleration may use fractional rows.
public struct RecordScroll: Equatable, Sendable {
    public enum Density: Int, CaseIterable, Sendable {
        case spacious = 4
        case compact = 6
    }

    public let count: Int
    public private(set) var density: Density
    public private(set) var position: Double = 0
    public private(set) var capacity: Int

    public init(count: Int, density: Density = .compact) {
        self.count = max(0, count)
        self.density = density
        self.capacity = density.rawValue
    }

    public var limit: Double { Double(max(0, count - capacity)) }
    public var visible: Range<Int> {
        Int(position)..<min(count, Int(position.rounded(.up)) + capacity)
    }

    /// Top and height in fractions of the track. A short list has no scroll range.
    public var thumbTop: Double { count == 0 ? 0 : position / Double(count) }
    public var thumbHeight: Double { count == 0 ? 1 : min(1, Double(capacity) / Double(count)) }

    public mutating func move(to row: Double) {
        guard row.isFinite else { return }
        position = max(0, min(limit, row))
    }

    public mutating func step(_ rows: Int) {
        move(to: position.rounded() + Double(rows))
    }

    public mutating func setDensity(_ density: Density) {
        self.density = density
        setCapacity(density.rawValue)
    }

    /// A resizable viewport can fit more rows at the same typographic density.
    public mutating func setCapacity(_ rows: Int) {
        capacity = max(1, rows)
        move(to: position)
    }
}
