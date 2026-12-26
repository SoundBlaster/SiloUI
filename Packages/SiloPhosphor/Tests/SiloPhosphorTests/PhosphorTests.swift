import Foundation
import SiloCore
import SiloPhosphor
import Testing

private func sample(_ on: Bool) -> Scene {
    var scene = Scene(size: CGSize(width: 30, height: 30))
    scene.draw(.text("A", in: CGRect(x: 0, y: 0, width: 15, height: 14), size: 12, alignment: .leading),
               ink: .highlight, traceID: "ignored")
    if on {
        scene.draw(.path([.zero, CGPoint(x: 5, y: 0), CGPoint(x: 5, y: 15)], width: 1),
                   ink: .cyan, intensity: 0.6, traceID: "active")
    }
    return scene
}

@Test func elapsedTimeIsIndependentOfRefreshRate() {
    for hz in [60, 120] {
        var history = Phosphor()
        history.update(sample(true), mode: .persistence, at: 0)
        #expect(history.frame(at: 0).elements.last!.intensity > 0.6)
        history.update(sample(false), mode: .persistence, at: 1)
        for i in 1...(hz / 5) { _ = history.frame(at: 1 + Double(i) / Double(hz)) }
        #expect(abs(history.frame(at: 1.2).elements.last!.intensity - 0.6 / 16) < 0.00001)
        #expect(history.frame(at: 1.41) == sample(false))
        #expect(!history.isAnimating(at: 1.41))
    }
}

@Test func beamHasConstantSpeedAndReversesWithoutCompleting() {
    var history = Phosphor(sweepDuration: 0.2)
    history.update(sample(true), mode: .beam, at: 0)
    #expect(history.frame(at: 0).elements.count == 1)
    let partial = Primitive.path([.zero, CGPoint(x: 5, y: 0), CGPoint(x: 5, y: 5)], width: 1)
    let frame = history.frame(at: 0.1)
    #expect(frame.elements[1].primitive == partial)
    #expect(frame.elements.last?.ink == .highlight)
    guard case let .path(points, width) = frame.elements.last?.primitive else {
        Issue.record("Missing beam tip")
        return
    }
    #expect(points.last == CGPoint(x: 5, y: 5))
    #expect(width > 1)
    history.update(sample(false), mode: .beam, at: 0.1)
    #expect(history.frame(at: 0.12).elements.last?.primitive == partial)
    history.update(sample(false), mode: .instant, at: 0.13)
    #expect(history.frame(at: 0.13) == sample(false))
    #expect(!history.isAnimating(at: 0.13))
}

@Test func textAndUnchangedFramesNeverRetrigger() {
    var history = Phosphor()
    history.update(sample(false), mode: .beam, at: 0)
    #expect(!history.isAnimating(at: 0))
    history.update(sample(true), mode: .beam, at: 1)
    history.update(sample(true), mode: .beam, at: 1.4)
    #expect(!history.isAnimating(at: 1.6))
    history.update(Scene(size: CGSize(width: 90, height: 100)), mode: .beam, at: 1.61)
    #expect(history.frame(at: 1.61).elements.isEmpty)
}

@Test func keypadStartTimesStayDistinctAndBounded() {
    var scene = Scene(size: CGSize(width: 320, height: 320))
    for i in 0..<20 {
        let box = CGRect(x: (i % 4) * 70, y: (i / 4) * 60, width: 54, height: 42)
        scene.draw(.outline(box, width: 1), ink: .phosphor, traceID: "key.\(i)")
    }
    var history = Phosphor(sweepDuration: 0.23)
    history.update(scene, mode: .beam, at: 0)
    let tips = history.frame(at: 0.135).elements.filter { $0.ink == .highlight }
    #expect(tips.count > 10 && tips.count < 20)
    #expect(history.frame(at: 0.185).elements.filter { $0.ink == .highlight }.count == 20)
    #expect(history.frame(at: 0.415).elements.allSatisfy { $0.ink == .phosphor })
}

@Test func outlinesStartInSequenceAndEndTogetherWithTheirTrails() {
    var scene = Scene(size: CGSize(width: 80, height: 40))
    for i in 0...1 {
        scene.draw(.outline(CGRect(x: 4 + 36 * i, y: 4, width: 28, height: 24), width: 1),
                   ink: .cyan, traceID: "button.\(i)")
    }
    var history = Phosphor(sweepDuration: 0.2)
    history.update(scene, mode: .beam, at: 0)
    let early = history.frame(at: 0.006)
    #expect(early.elements.filter { $0.ink == .highlight }.count == 1)
    let both = history.frame(at: 0.12)
    #expect(both.elements.filter { $0.ink == .highlight }.count == 2)
    #expect(history.frame(at: 0.22).elements.allSatisfy { $0.ink == .cyan })
    #expect(history.isAnimating(at: 0.605))
    #expect(!history.isAnimating(at: 0.62))
    #expect(history.frame(at: 0.62) == scene)
    history.update(scene, mode: .instant, at: 1)
    #expect(history.frame(at: 1) == scene)
    history.update(scene, mode: .persistence, at: 2)
    #expect(history.frame(at: 2).elements.map(\.primitive) == scene.elements.map(\.primitive))
}
