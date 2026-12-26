import Foundation
import MessagePreviewFeature
import Observation

@MainActor
@Observable
final class ComparisonModel {
    private(set) var preview: MessagePreview
    private(set) var instant = false
    var glow = 0.6
    @ObservationIgnored private var resumeDirection: MessagePreview.Direction?

    init(message: PreviewMessage) {
        preview = MessagePreview(message: message)
    }

    var running: Bool { preview.direction != nil }
    var willClose: Bool {
        switch preview.direction {
        case .opening: true
        case .closing: false
        case nil: preview.progress == 1
        }
    }

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    func setInstant(_ enabled: Bool) {
        instant = enabled
        guard enabled else { return }
        let target = preview.direction ?? resumeDirection ?? (preview.progress > 0 ? .opening : .closing)
        preview.play(target, at: now, instant: true)
        resumeDirection = nil
    }

    func togglePanel() {
        resumeDirection = nil
        preview.play(willClose ? .closing : .opening, at: now, instant: instant)
    }

    func playOrPause() {
        if running {
            pause()
        } else if instant {
            togglePanel()
        } else {
            if preview.progress == 1 { preview.seek(to: 0) }
            preview.play(resumeDirection ?? .opening, at: now)
            resumeDirection = nil
        }
    }

    func pause() {
        guard let direction = preview.direction else { return }
        preview.pause(at: now)
        resumeDirection = (0 < preview.progress && preview.progress < 1) ? direction : nil
    }

    func seek(to fraction: Double) {
        resumeDirection = nil
        preview.seek(to: fraction)
    }

    func tick() {
        preview.advance(to: now)
    }
}
