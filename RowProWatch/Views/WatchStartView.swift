import SwiftUI

struct WatchStartView: View {
    @EnvironmentObject var workoutManager: WatchWorkoutManager

    var body: some View {
        VStack(spacing: 12) {
            Spacer()

            Image(systemName: "oar.2.crossed")
                .font(.system(size: 40))
                .foregroundColor(.blue)

            Text("RowPro")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)

            Spacer()

            NavigationLink(destination: WatchWorkoutView(), isActive: $workoutManager.showWorkoutView) {
                HStack {
                    Image(systemName: "play.fill")
                    Text("Démarrer")
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.green)
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())

            if let last = workoutManager.lastSessionSummary {
                VStack(spacing: 2) {
                    Text(last.dateString)
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                    HStack(spacing: 8) {
                        Label(last.distanceString, systemImage: "arrow.right")
                        Label(last.durationString, systemImage: "clock")
                    }
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 4)
        .navigationBarHidden(true)
        .sheet(isPresented: $workoutManager.showSummaryView) {
            WatchSummaryView()
                .environmentObject(workoutManager)
        }
    }
}
