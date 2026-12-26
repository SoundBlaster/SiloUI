import CitizenRecordFeature
import SiloCanvas
import SiloCore
import SiloZeroKit
import SwiftUI

struct VectorRecord: View {
    @Environment(\.siloEffects) private var effects
    let record: CitizenRecord
    let layout: RecordLayout
    let glow: Double
    let metal: Bool
    var replay: Int = 0
    var probe: MetalProbe? = nil

    var body: some View {
        let scene = RecordScene.make(record, layout: layout, portrait: RecordPortrait.mara)
        Group {
            if metal {
                SiloMetalSurface(scene: scene, glow: glow, typography: .condensed,
                                 motion: effects.mode, lines: effects.lines,
                                 traceScope: "\(layout.scroll.capacity).\(replay)", probe: probe)
            } else {
                SiloSurface(scene: scene, glow: glow, typography: .condensed, lines: effects.lines)
            }
        }
        .frame(width: RecordLayout.size.width, height: RecordLayout.size.height)
    }
}
