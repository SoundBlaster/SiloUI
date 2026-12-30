import Testing
import ZeroKitCore
import SiloZeroKit

@Test func viewportMeasuresOnlyUncachedRowsAndKeepsItsAnchor() {
    for count in [10_000, 100_000] {
        var list = SiloVirtualList()
        var axis = ScrollAxisState()
        var measured = Set<Int>()
        var calls = 0
        func height(_ i: Int) -> Float? {
            guard measured.insert(i).inserted else { return nil }
            calls += 1
            return i.isMultiple(of: 2) ? 30 : 70
        }
        list.rebuild(heights: Array(repeating: 50, count: count))
        let target = count - 120
        let first = list.prepare(axis: &axis, viewport: 300, overscan: 100,
                                 target: target, inset: { _ in 7 }, measure: height)
        #expect(first.contains(target))
        #expect(abs(axis.offset - list.layout.topY(for: target) - 7) <= 1)
        #expect(first.allSatisfy { measured.contains($0) })
        #expect(calls < 20)
        let cold = calls
        let warm = list.prepare(axis: &axis, viewport: 300, overscan: 100, measure: height)
        #expect(first == warm && calls == cold)
        let start = list.prepare(axis: &axis, viewport: 300, target: 0, measure: height)
        #expect(start.first == 0)
        #expect(axis.offset == 0)
        let back = list.prepare(axis: &axis, viewport: 300, overscan: 100,
                                target: target, inset: { _ in 7 }, measure: height)
        #expect(first == back)
        #expect(abs(axis.offset - list.layout.topY(for: target) - 7) <= 1)
        #expect(calls < 36)
    }
}

@Test func viewportShrinksEstimatesAndClampsARevealToTheEnd() {
    var list = SiloVirtualList()
    var axis = ScrollAxisState()
    var rows = Set<Int>()
    list.rebuild(heights: Array(repeating: 100, count: 100))
    let range = list.prepare(axis: &axis, viewport: 180, target: 99, measure: { index in
        rows.insert(index).inserted ? 20 : nil
    })
    #expect(range == 91..<100)
    #expect(rows.count == 9)
    #expect(axis.offset == axis.maxOffset)
    #expect(list.layout.bottomY(for: 99) - axis.offset == 180)
    list.rebuild(heights: [])
    #expect(list.prepare(axis: &axis, viewport: 180, target: 3).isEmpty)
    #expect(axis.offset == 0 && axis.maxOffset == 0)
}

@Test func largeRowRetainsItsWithinRowOffsetDuringMeasurement() {
    var list = SiloVirtualList()
    var axis = ScrollAxisState()
    list.rebuild(heights: [100, 100, 100, 100])
    let range = list.prepare(axis: &axis, viewport: 64, target: 2, inset: { _ in 83 }, measure: { i in
        i == 2 ? 500 : nil
    })
    #expect(range == 2..<3)
    #expect(axis.offset == 283)
    #expect(list.prepare(axis: &axis, viewport: 0).isEmpty)
}

@Test func expandingFirstMeasurementDoesNotPinTheTopToTheBottom() {
    var list = SiloVirtualList()
    var axis = ScrollAxisState()
    list.rebuild(heights: [30, 30])
    let visible = list.prepare(axis: &axis, viewport: 100, measure: { $0 == 0 ? 160 : 30 })
    #expect(axis.offset == 0)
    #expect(visible == 0..<1)
}

@Test func changingMeasurementsRunAtMostOncePerRowAndKeepSourceTarget() {
    var list = SiloVirtualList()
    var axis = ScrollAxisState()
    list.rebuild(heights: [30, 30, 30, 30, 30])
    var counts = Array(repeating: 0, count: 5)
    let visible = list.prepare(axis: &axis, viewport: 100, overscan: 100, target: 1, inset: { _ in 4 },
                               measure: { i in
        counts[i] += 1
        return counts[i].isMultiple(of: 2) ? 30 : 160
    })
    #expect(visible.contains(1))
    #expect(counts.allSatisfy { $0 <= 1 })
    #expect(axis.offset == list.layout.topY(for: 1) + 4)
}

@Test func invalidDestinationMeasurementKeepsEstimateAndDefaultsToRowOrigin() {
    for invalid: Float in [.infinity, -.infinity, .nan] {
        var list = SiloVirtualList()
        var axis = ScrollAxisState()
        list.rebuild(heights: [45, 80, 90, 105])
        let visible = list.prepare(axis: &axis, viewport: 90, target: 1, inset: { _ in invalid },
                                   measure: { _ in invalid })
        #expect(list.layout.height(for: 1) == 80)
        #expect(axis.contentExtent == 320)
        #expect(axis.offset == 45)
        #expect(visible == 1..<3)
    }
}
