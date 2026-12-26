#if DEBUG
import CitizenRecordFeature
import SiloZeroKit
import SwiftUI

/// Isolated identical scroll workload, without the native card or the laboratory controls.
struct RecordProfile: View {
    let record: CitizenRecord
    let metal: Bool
    @StateObject private var run = ProfileRun()

    var body: some View {
        var scroll = RecordScroll(count: record.log.count)
        scroll.move(to: scroll.limit * run.fraction)
        return VectorRecord(record: record, layout: RecordLayout(scroll: scroll), glow: 0.6,
                            metal: metal, probe: run.probe)
            .onAppear { run.start(name: metal ? "metal" : "canvas") }
            .onDisappear { run.stop() }
    }
}
#endif
