import SwiftUI

enum LabStyle {
    static let accent = Color(red: 0.39, green: 0.93, blue: 0.79)
    static let base = Color(red: 0.046, green: 0.054, blue: 0.065)
    static let control = Color(white: 0.12)
    static let dim = Color(white: 0.66)
}

/// A striped S drawn at the display's native scale.
struct SiloMark: View {
    var body: some View {
        Canvas { context, size in
            let ink = GraphicsContext.Shading.color(LabStyle.accent)
            let unit = size.width / 10
            for (row, span) in [(0, 1...9), (1, 0...3), (2, 0...8), (3, 6...9), (4, 0...8)] {
                let rect = CGRect(
                    x: CGFloat(span.lowerBound) * unit, y: CGFloat(row) * 2 * unit,
                    width: CGFloat(span.count) * unit, height: 1.32 * unit
                )
                context.fill(Path(roundedRect: rect, cornerRadius: unit * 0.4), with: ink)
            }
        }
        .accessibilityHidden(true)
    }
}
