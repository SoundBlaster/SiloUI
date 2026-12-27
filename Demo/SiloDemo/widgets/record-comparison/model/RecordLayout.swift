import CitizenRecordFeature
import Foundation

/// Both surfaces use the same visible window in logical points.
struct RecordLayout {
    static let size = CGSize(width: 360, height: 234)
    static let entries = CGRect(x: 0, y: 111, width: 360, height: 114)
    static let photo = CGRect(x: 271, y: 4, width: 84, height: 84)
    static let borderInset: CGFloat = 5
    let scroll: RecordScroll
    var size: CGSize = Self.size

    var frame: CGRect {
        CGRect(x: Self.borderInset, y: Self.photo.minY, width: size.width - 2 * Self.borderInset,
               height: size.height - Self.photo.minY - Self.borderInset)
    }

    var photo: CGRect { Self.photo.offsetBy(dx: size.width - Self.size.width, dy: 0) }

    var entries: CGRect {
        CGRect(x: 0, y: Self.entries.minY, width: size.width,
               height: Self.entries.height + size.height - Self.size.height)
    }

    var rowHeight: CGFloat { entries.height / CGFloat(scroll.capacity) }
    var thumb: CGRect {
        CGRect(x: entries.width - 13, y: scroll.thumbTop * entries.height,
               width: 3, height: scroll.thumbHeight * entries.height)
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
        return origin + translation * units / entries.height
    }
}
