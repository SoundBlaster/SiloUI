import CitizenRecordFeature
import SwiftUI

struct NativeRecord: View {
    let record: CitizenRecord
    let layout: RecordLayout

    var body: some View {
        let area = RecordLayout.entries
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [Color(red: 0.12, green: 0.47, blue: 0.92), Color(red: 0.1, green: 0.2, blue: 0.55),
                         Color(red: 0.09, green: 0.12, blue: 0.3)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Path { path in
                // Draw the accent within the card's bounds, including its accessibility frame.
                let rect = CGRect(x: -245, y: -137.5, width: 490, height: 275)
                let transform = CGAffineTransform(translationX: 41, y: -90).rotated(by: -.pi / 6)
                path.addEllipse(in: rect, transform: transform)
            }
                .fill(.white.opacity(0.085))
                .accessibilityHidden(true)
            identity
            RoundedRectangle(cornerRadius: 13)
                .fill(.black.opacity(0.28))
                .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(.white.opacity(0.14)) }
                .frame(width: 348, height: 144)
                .offset(x: 6, y: 84)
            HStack {
                Text("Service log").font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(layout.rangeLabel)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(.horizontal, 17)
            .frame(height: 25)
            .offset(y: 84)
            Divider().frame(width: 324).offset(x: 18, y: 109)
            entries
                .frame(width: area.width, height: area.height)
                .clipped()
                .offset(y: area.minY)
        }
        .frame(width: RecordLayout.size.width, height: RecordLayout.size.height)
        .clipped()
    }

    private var identity: some View {
        HStack(spacing: 12) {
            Image(.maraEllis)
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(Circle())
                .overlay { Circle().strokeBorder(.white.opacity(0.45), lineWidth: 1) }
            VStack(alignment: .leading, spacing: 3) {
                Text(record.givenName + " " + record.familyName)
                    .font(.system(size: 20, weight: .semibold))
                Text(record.occupation)
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.84))
            }
            Spacer(minLength: 3)
            VStack(alignment: .trailing, spacing: 6) {
                Text("Level \(record.level)")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.16), in: Capsule())
                Text("ID " + record.number)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .padding(.horizontal, 16)
        .frame(height: 84)
    }

    private var entries: some View {
        let compact = layout.scroll.density == .compact
        return ZStack(alignment: .topLeading) {
            ForEach(layout.scroll.visible, id: \.self) { index in
                let entry = record.log[index]
                HStack(spacing: 9) {
                    Text(entry.date)
                        .font(.system(size: compact ? 11 : 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 51, alignment: .leading)
                    Text(entry.note)
                        .font(.system(size: compact ? 13 : 16))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 18)
                .frame(height: layout.rowHeight)
                .offset(y: layout.rowY(index))
            }
            Capsule()
                .fill(.white.opacity(0.5))
                .frame(width: layout.thumb.width, height: layout.thumb.height)
                .offset(x: layout.thumb.minX - 1, y: layout.thumb.minY)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
