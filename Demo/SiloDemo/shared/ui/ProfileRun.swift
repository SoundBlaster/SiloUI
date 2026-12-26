#if DEBUG
import SiloZeroKit
import SwiftUI

/// Use one timebase and sampling window for both Record renderers and the real Judicial page.
@MainActor
final class ProfileRun: NSObject, ObservableObject {
    @Published var fraction = 0.0
    let probe = MetalProbe()
    private var link: CADisplayLink?
    private var startTime: CFTimeInterval?
    private var last: CFTimeInterval?
    private var samples = [Double]()
    private var name = ""
    private var update: ((Double) -> Void)?
    private var lowPowerAtStart = false
    private var initialThermalState = 0
    private var peak = 0.0
    private var missed = 0

    func start(name: String, update: ((Double) -> Void)? = nil) {
        guard link == nil else { return }
        self.name = name
        self.update = update
        lowPowerAtStart = ProcessInfo.processInfo.isLowPowerModeEnabled
        initialThermalState = ProcessInfo.processInfo.thermalState.rawValue
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() { link?.invalidate(); link = nil; update = nil }

    @objc private func tick(_ link: CADisplayLink) {
        if startTime == nil { startTime = link.timestamp }
        let elapsed = link.timestamp - (startTime ?? link.timestamp)
        // One second warmup, then one traversal in each direction over four seconds.
        // The last tick can overshoot by a fraction of a row. End at the exact first row.
        fraction = elapsed >= 5 ? 0 : (1 - cos((elapsed - 1) * .pi / 2)) * 0.5
        update?(fraction)
        guard elapsed >= 1 else { return }
        if let last {
            let dt = link.timestamp - last
            samples.append(dt * 1000)
            let interval = link.targetTimestamp - link.timestamp
            if interval > 0 { missed += max(0, Int((dt / interval).rounded()) - 1) }
        } else {
            probe.reset()
        }
        self.last = link.timestamp
        peak = max(peak, footprint())
        guard elapsed >= 5, !samples.isEmpty else { return }
        stop()
        Task {
            try? await Task.sleep(for: .milliseconds(200))
            await self.finish()
        }
    }

    private func finish() async {
        samples.sort()
        var report = probe.metrics()
        let window = samples.reduce(0, +) / 1000
        report["sampleSeconds"] = window
        report["displayLinkHz"] = Double(samples.count) / window
        report["displayLinkP99ms"] = samples[Int(Double(samples.count - 1) * 0.99)]
        report["displayLinkMaxMs"] = samples.last
        report["lowPowerAtStart"] = lowPowerAtStart ? 1 : 0
        report["thermalAtStart"] = Double(initialThermalState)
        report["thermalAtEnd"] = Double(ProcessInfo.processInfo.thermalState.rawValue)
        report["displayLinkP50ms"] = samples[samples.count / 2]
        report["displayLinkP95ms"] = samples[Int(Double(samples.count - 1) * 0.95)]
        report["displayLinkSamples"] = Double(samples.count)
        report["estimatedMissedCallbacks"] = Double(missed)
        report["peakFootprintMiB"] = peak
        report["lowPowerMode"] = ProcessInfo.processInfo.isLowPowerModeEnabled ? 1 : 0
        report["timeSince1970"] = Date().timeIntervalSince1970
        // Wait past ZeroKit's idle suspension and resource reclamation deadlines.
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        report["idleFootprintMiB"] = footprint()
        if let idle = probe.isIdle { report["displayLinkSuspended"] = idle ? 1 : 0 }
        do {
            let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: URL.documentsDirectory.appending(path: name + ".json"), options: .atomic)
        } catch {
            NSLog("Profile write failed: %@", error.localizedDescription)
        }
        if name != "canvas" {
            let filename = name == "metal" ? "record.png" : name + ".png"
            if name == "metal" { fraction = 6.0 / 14 }
            Task {
                try? await Task.sleep(for: .milliseconds(200))
                capturePNG(filename)
            }
        }
    }

    func capturePNG(_ filename: String) {
        probe.snapshot { image in
            guard let image, let data = UIImage(cgImage: image).pngData() else { return }
            do {
                try data.write(to: URL.documentsDirectory.appending(path: filename), options: .atomic)
            } catch { NSLog("Capture failed: %@", error.localizedDescription) }
        }
    }

    private func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let capacity = Int(count)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }
}
#endif
