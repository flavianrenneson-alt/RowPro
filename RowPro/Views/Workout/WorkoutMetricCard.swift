import SwiftUI

struct WorkoutMetricCard: View {
    let title: String
    let value: String
    let unit: String
    var isHighlighted: Bool = false
    var pulseAnimation: Bool = false

    @State private var isPulsing = false

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            Text(value)
                .font(.system(.title2, design: .monospaced, weight: .bold))
                .foregroundStyle(isHighlighted ? .red : .primary)
                .scaleEffect(isPulsing ? 1.08 : 1.0)
                .animation(
                    pulseAnimation ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true) : .default,
                    value: isPulsing
                )
                .onAppear {
                    if pulseAnimation { isPulsing = true }
                }

            Text(unit)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground).opacity(0.6))
        )
    }
}

struct LargeTimerView: View {
    let elapsed: TimeInterval

    var body: some View {
        Text(FormatUtils.durationString(elapsed))
            .font(.system(size: 56, weight: .thin, design: .monospaced))
            .foregroundStyle(.primary)
            .padding(.vertical, 8)
    }
}
