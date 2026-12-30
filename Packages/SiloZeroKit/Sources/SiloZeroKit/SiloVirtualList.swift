import Foundation
import ZeroKitCore

/// Visible rows for a host-owned scroll axis. The host supplies estimated heights
/// on rebuild and measures only rows missing from its content cache.
public struct SiloVirtualList: Sendable {
    public private(set) var layout = VirtualListLayout()

    public init() {}

    public mutating func rebuild(heights: [Float]) {
        layout.rebuild(heights: heights)
    }

    /// With a target, reveal its bounds or align the specified point in the measured row
    /// to the top of the viewport. Return nil from measure for already measured rows.
    /// Rows newly exposed by height corrections are measured before this call returns.
    public mutating func prepare(axis: inout ScrollAxisState, viewport: Float, overscan: Float = 0,
                                 target: Int? = nil, inset: ((Int) -> Float)? = nil,
                                 measure: (Int) -> Float? = { _ in nil }) -> Range<Int> {
        let height = viewport.isFinite ? max(0, viewport) : 0
        var offset = axis.offset.isFinite ? axis.offset : 0
        let destination = target.flatMap { (0..<layout.count).contains($0) ? $0 : nil }
        var visited = IndexSet()
        var aligned: Float?
        if let target = destination {
            visited.insert(target)
            if let measured = measure(target), measured.isFinite {
                layout.updateHeight(at: target, to: measured)
            }
            let y = layout.topY(for: target)
            if let inset {
                let point = inset(target)
                let inside = point.isFinite ? point : 0
                aligned = inside
                offset = y + inside
            } else {
                offset = min(y, max(offset, layout.bottomY(for: target) - height))
            }
        }
        var visible = 0..<0
        while height > 0 {
            offset = min(max(0, offset), max(0, layout.totalHeight - height))
            let range = layout.visibleRange(scrollOffsetY: offset, viewportHeight: height, overscan: max(0, overscan))
            visible = range
            var changed = false
            for i in range where !visited.contains(i) {
                guard let measured = measure(i), measured.isFinite, measured != layout.height(for: i) else { continue }
                // ZeroKit pins even a zero offset if all estimates initially fit.
                // During an explicit source jump the target takes priority over bottom pinning.
                if offset == 0 || aligned != nil {
                    layout.updateHeight(at: i, to: measured)
                } else {
                    layout.updateHeightPreservingAnchor(at: i, to: measured, scrollOffsetY: &offset,
                                                        viewportHeight: height, pinBottomThresholdPt: 0)
                }
                changed = true
            }
            guard changed else { break }
            visited.insert(integersIn: range)
            if let target = destination {
                let y = layout.topY(for: target)
                if let aligned { offset = y + aligned }
                else { offset = min(y, max(offset, layout.bottomY(for: target) - height)) }
            }
        }
        axis.updateExtents(content: layout.totalHeight, viewport: height)
        axis.offset = min(max(0, offset), axis.maxOffset)
        return visible
    }
}
