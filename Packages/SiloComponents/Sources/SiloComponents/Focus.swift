import Foundation
import SiloCore

public extension SiloLayout {
    /// Frame-local feedback clipped to the visible target. Draw keyboard focus over
    /// the pressed button. Neither indicator enters a renderer's animated trace history.
    func scene(focusedOn id: String?, pressed pressedID: String? = nil) -> Scene {
        func target(_ id: String?) -> Target? {
            guard let id else { return nil }
            let matches = targets.filter { $0.id == id }
            return matches.count == 1 ? matches.first : nil
        }

        var result = scene
        if let button = target(pressedID), button.role == .button {
            let frame = button.frame
            result.draw(.fill(frame), ink: .cyan, intensity: 0.19, clip: frame)
            let edge = CGRect(x: frame.minX, y: frame.minY, width: min(3, frame.width), height: frame.height)
            result.draw(.fill(edge), ink: .highlight, clip: frame)
        }
        guard let frame = target(id)?.frame else { return result }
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
