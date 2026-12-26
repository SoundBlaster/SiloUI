import CitizenRecordFeature
import Foundation

/// Both surfaces use the same visible window in logical points.
struct RecordLayout {
    static let size = CGSize(width: 360, height: 234)
    static let entries = CGRect(x: 0, y: 111, width: 360, height: 114)
    static let photo = CGRect(x: 271, y: 4, width: 84, height: 84)
    let scroll: RecordScroll

    var rowHeight: CGFloat { Self.entries.height / CGFloat(scroll.capacity) }
    var thumb: CGRect {
        CGRect(x: 347, y: scroll.thumbTop * Self.entries.height,
               width: 3, height: scroll.thumbHeight * Self.entries.height)
    }

    var rangeLabel: String {
        let range = scroll.visible
        let first = range.isEmpty ? 0 : range.lowerBound + 1
        return String(format: "%02d–%02d / %02d", first, range.upperBound, scroll.count)
    }

    func rowY(_ index: Int) -> CGFloat {
        (Double(index) - scroll.position) * rowHeight
    }

    func draggedPosition(from origin: Double, translation: CGFloat, track: Bool) -> Double {
        let units = track ? Double(scroll.count) : -Double(scroll.capacity)
        return origin + translation * units / Self.entries.height
    }
}
