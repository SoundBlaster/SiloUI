import MessagePreviewFeature
import SwiftUI

struct NativePreview: View {
    let frame: PreviewFrame

    var body: some View {
        let layout = PanelGeometry(frame: frame)
        ZStack(alignment: .topLeading) {
            Wallpaper()
            RoundedRectangle(cornerRadius: 15)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 15)
                        .strokeBorder(.white.opacity(0.24), lineWidth: 0.75)
                }
                .frame(width: layout.panel.width, height: layout.panel.height)
                .position(x: layout.panel.midX, y: layout.panel.midY)
            HStack(spacing: 7) {
                Image(systemName: "envelope.fill")
                    .font(.system(size: 13))
                Text("1 new message").font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(frame.message.time).monospacedDigit()
                Image(systemName: "chevron.down")
                    .rotationEffect(.degrees(frame.panel * 180))
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.white.opacity(0.89))
            .padding(.horizontal, 13)
            .frame(width: layout.header.width, height: layout.header.height)
            .position(x: layout.header.midX, y: layout.header.midY)
            if frame.card > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    Text(frame.message.sender).font(.system(size: 14, weight: .semibold))
                    Text(frame.message.subject).font(.system(size: 17))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .frame(width: 292, height: 70, alignment: .leading)
                .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 12))
                .scaleEffect(frame.cardScale)
                .opacity(frame.card)
                .position(x: layout.card.midX, y: layout.card.midY)
            }
        }
        .frame(width: PanelGeometry.viewport.width, height: PanelGeometry.viewport.height)
    }
}

private struct Wallpaper: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.08, green: 0.11, blue: 0.27),
                                    Color(red: 0.19, green: 0.27, blue: 0.65),
                                    Color(red: 0.04, green: 0.61, blue: 0.88)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Ellipse()
                .fill(LinearGradient(colors: [.indigo, Color(red: 0.34, green: 0.63, blue: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 400, height: 280)
                .rotationEffect(.degrees(-30))
                .position(x: 92, y: -60)
            Ellipse()
                .fill(LinearGradient(colors: [Color(red: 0.11, green: 0.23, blue: 0.67), .black],
                                     startPoint: .top, endPoint: .bottom))
                .overlay { Ellipse().stroke(.cyan.opacity(0.5), lineWidth: 1.2) }
                .frame(width: 550, height: 246)
                .rotationEffect(.degrees(-18))
                .position(x: 258, y: 224)
        }
        .frame(width: PanelGeometry.viewport.width, height: PanelGeometry.viewport.height)
        .clipped()
    }
}
