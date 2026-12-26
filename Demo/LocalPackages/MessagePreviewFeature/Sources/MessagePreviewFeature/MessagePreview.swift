/// Content and playback are independent of the host's choice of renderer or clock.
public struct PreviewMessage: Equatable, Sendable {
    public let sender: String
    public let subject: String
    public let time: String

    public init(sender: String, subject: String, time: String) {
        self.sender = sender
        self.subject = subject
        self.time = time
    }
}

/// The complete visual state at one instant, shared by both renderers.
public struct PreviewFrame: Equatable, Sendable {
    public let message: PreviewMessage
    public let progress: Double
    public let panel: Double
    public let card: Double

    public var cardScale: Double { 0.55 + 0.45 * card }
}

/// A reversible, pauseable timeline. The caller supplies monotonic seconds.
public struct MessagePreview: Sendable {
    public enum Direction: Sendable { case opening, closing }

    public static let panelDuration = 0.53
    public static let cardDuration = 0.43
    public static let duration = panelDuration + cardDuration
    public static let panelStop = panelDuration / duration

    public let message: PreviewMessage
    public private(set) var progress: Double
    public private(set) var direction: Direction?
    private var lastTime = 0.0

    public init(message: PreviewMessage, isOpen: Bool = true) {
        self.message = message
        progress = isOpen ? 1 : 0
    }

    public var frame: PreviewFrame {
        let time = progress * Self.duration
        return PreviewFrame(
            message: message,
            progress: progress,
            panel: Self.ease(time / Self.panelDuration),
            card: Self.ease((time - Self.panelDuration) / Self.cardDuration)
        )
    }

    public mutating func seek(to fraction: Double) {
        direction = nil
        progress = min(1, max(0, fraction))
    }

    /// Change direction in place, without starting another animation job.
    public mutating func play(_ newDirection: Direction, at time: Double, instant: Bool = false) {
        advance(to: time)
        let end = newDirection == .opening ? 1.0 : 0.0
        if instant || progress == end {
            seek(to: end)
        } else {
            lastTime = time
            direction = newDirection
        }
    }

    public mutating func pause(at time: Double) {
        advance(to: time)
        direction = nil
    }

    public mutating func advance(to time: Double) {
        guard let direction, time > lastTime else { return }
        let step = (time - lastTime) / Self.duration
        lastTime = time
        let next = progress + (direction == .opening ? step : -step)
        if next >= 1 || next <= 0 {
            seek(to: next)
        } else {
            progress = next
        }
    }

    // A smooth approximation. The cut in the reference prevents a reliable curve fit.
    private static func ease(_ value: Double) -> Double {
        let t = min(1, max(0, value))
        return t * t * (3 - 2 * t)
    }
}
