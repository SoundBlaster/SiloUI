import Foundation
import SiloCore

public extension SiloLayout {
    /// A frame-local focus indicator. The four marks use the visible target rectangle
    /// and never enter a renderer's animated trace history.
    func scene(focusedOn id: String?) -> Scene {
        guard let id else { return scene }
        let matches = targets.filter { $0.id == id }
        guard matches.count == 1, let frame = matches.first?.frame else { return scene }
        var result = scene
        let inset = min(3, min(frame.width, frame.height) * 0.2)
        let rect = frame.insetBy(dx: inset, dy: inset)
        let length = min(8, min(rect.width, rect.height) * 0.3)
        for x in [rect.minX, rect.maxX] {
            for y in [rect.minY, rect.maxY] {
                let dx = x == rect.minX ? length : -length
                let dy = y == rect.minY ? length : -length
                let points = [CGPoint(x: x + dx, y: y), CGPoint(x: x, y: y), CGPoint(x: x, y: y + dy)]
                result.draw(.path(points, width: 3.5), ink: .background, clip: frame)
                result.draw(.path(points, width: 1.8), ink: .amber, clip: frame)
            }
        }
        return result
    }
}
