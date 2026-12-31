import SwiftUI

struct WatchSummaryView: View {
    @EnvironmentObject var workoutManager: WatchWorkoutManager
    @Environment(\.dismiss) var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text("Résumé")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.green)

                Divider()

                SummaryRow(icon: "arrow.right", label: "Distance", value: workoutManager.distanceString + " km", color: .blue)
                SummaryRow(icon: "clock", label: "Durée", value: workoutManager.elapsedTimeString, color: .white)
                SummaryRow(icon: "gauge.medium", label: "Allure moy.", value: workoutManager.avgPaceString + " /500m", color: .orange)
                SummaryRow(icon: "speedometer", label: "Vitesse moy.", value: workoutManager.avgSpeedString + " km/h", color: .green)

                Divider()

                SummaryRow(icon: "heart.fill", label: "FC moy.", value: "\(workoutManager.avgHeartRate) BPM", color: .red)
                SummaryRow(icon: "heart.fill", label: "FC max.", value: "\(workoutManager.maxHeartRate) BPM", color: .red)

                Divider()

                SummaryRow(icon: "metronome", label: "Cadence moy.", value: "\(workoutManager.avgStrokeRate) SPM", color: .yellow)
                SummaryRow(icon: "number", label: "Total coups", value: "\(workoutManager.strokeCount)", color: .yellow)
                SummaryRow(icon: "flame.fill", label: "Calories", value: "\(workoutManager.activeCalories) kcal", color: .pink)

                Button {
                    workoutManager.resetWorkout()
                    dismiss()
                } label: {
                    Text("Terminer")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.blue)
                        .cornerRadius(10)
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.top, 8)
            }
            .padding(.horizontal, 4)
        }
    }
}

struct SummaryRow: View {
    let icon: String
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundColor(color)
                .frame(width: 16)
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(.gray)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundColor(color)
        }
    }
}
