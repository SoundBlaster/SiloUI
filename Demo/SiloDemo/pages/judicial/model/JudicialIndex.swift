import Foundation
import JudicialFeature
import SiloComponents
import SiloCore

extension JudicialScene {
    // Each row covers twelve levels. Only the current search results contribute.
    var levelIndex: some SiloComponent {
        let counts = directory.matches.reduce(into: Array(repeating: 0, count: 12)) { counts, person in
            if (1...144).contains(person.level) { counts[(person.level - 1) / 12] += 1 }
        }
        let peak = max(1, counts.max() ?? 0)
        return SiloVStack {
            SiloHStack {
                SiloText("LEVEL INDEX", size: 19, ink: .phosphor)
                SiloText(String(format: "%02d FILES", directory.matches.count),
                         ink: .cyan, alignment: .trailing, font: .terminal)
            }.frame(height: 43)
            for (index, label) in ["UPPER", "MIDDLE", "LOWER"].enumerated() {
                let rows = (index * 4)..<(index * 4 + 4)
                SiloPanel(border: nil) {
                    SiloShape(intensity: 0.14) { .fill($0) }
                    SiloHStack {
                        SiloText(label, size: 13, ink: .phosphor)
                        SiloText(String(format: "%02d", counts[rows].reduce(0, +)), size: 13,
                                 ink: .phosphor, alignment: .trailing, font: .terminal)
                    }.padding(horizontal: 8)
                }.frame(height: 26)
                for row in rows {
                    let start = row * 12 + 1
                    SiloHStack(spacing: 14) {
                        SiloText(String(format: "%03d–%03d", start, start + 11), size: 13,
                                 ink: .cyan, font: .terminal).frame(width: 76)
                        SiloProgressBar(Double(counts[row]) / Double(peak)).frame(height: 9)
                        SiloText(String(format: "%02d", counts[row]), size: 13, alignment: .trailing,
                                 font: .terminal).frame(width: 30)
                    }.frame(height: .infinity).padding(horizontal: 8)
                }
            }
        }.padding(horizontal: 12, vertical: 8)
    }
}

/// The open file owns keyboard, touch and accessibility. Keep the list for context
/// without registering a second set of controls behind the active page.
struct RegistryBackdrop: SiloComponent {
    let content: any SiloComponent

    func render(in layout: inout SiloLayout) {
        let list = SiloLayout(size: layout.bounds.size) { content }
        var dimmed = Scene(size: layout.bounds.size)
        for item in list.scene.elements {
            dimmed.draw(item.primitive, ink: item.ink, intensity: item.intensity * 0.48,
                        typography: item.typography, clip: item.clip)
        }
        layout.add(dimmed, at: .zero)
    }
}
