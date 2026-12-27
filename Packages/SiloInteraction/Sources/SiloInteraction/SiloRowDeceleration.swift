import Foundation

/// A bounded vertical flick sampled by elapsed time, independent of the host's refresh rate.
/// All positions are in rows. Positive velocity (rows per second) advances through the list.
public struct SiloRowDeceleration: Equatable, Sendable {
    public let start: Double
    public let destination: Double
    public let duration: TimeInterval

    /// Returns nil for a slow release, an invalid range or a flick into a boundary.
    /// In that case the host can settle immediately on the nearest row.
    public init?(position: Double, velocity: Double, limit: Double) {
        guard position.isFinite, velocity.isFinite, limit.isFinite, limit > 0, limit == limit.rounded(),
              position >= 0, position <= limit, abs(velocity) >= 3 else { return nil }
        // Project a linear slowdown over 400 ms. Shorten the curve at a boundary
        // and adjust its duration after snapping to preserve the release speed.
        let projected = position + velocity * 0.2
        let end = min(limit, max(0, projected.rounded()))
        let seconds = 2 * ((end - position) / velocity)
        guard seconds > 0, seconds.isFinite else { return nil }
        start = position
        destination = end
        duration = seconds
    }

    /// Pass monotonic seconds since release. The last sample lands on the exact destination.
    public func position(at elapsed: TimeInterval) -> Double {
        guard elapsed > 0 else { return start }
        guard elapsed < duration else { return destination }
        let remaining = 1 - elapsed / duration
        return destination + (start - destination) * remaining * remaining
    }
}
