import SwiftUI

struct WatchWorkoutView: View {
    @EnvironmentObject var workoutManager: WatchWorkoutManager
    @State private var selectedPage = 0

    var body: some View {
        TabView(selection: $selectedPage) {
            metricsPage1.tag(0)
            metricsPage2.tag(1)
            controlsPage.tag(2)
        }
        .tabViewStyle(PageTabViewStyle())
        .navigationBarHidden(true)
        .onAppear {
            workoutManager.startWorkout()
        }
    }

    // MARK: - Page 1: Time, Distance, Speed, Pace

    private var metricsPage1: some View {
        VStack(spacing: 4) {
            // Elapsed time — large
            Text(workoutManager.elapsedTimeString)
                .font(.system(size: 36, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .minimumScaleFactor(0.7)

            Divider().background(Color.gray.opacity(0.5))

            HStack {
                MetricCell(
                    value: workoutManager.distanceString,
                    unit: "km",
                    color: .blue
                )
                MetricCell(
                    value: workoutManager.currentSpeedString,
                    unit: "km/h",
                    color: .green
                )
            }

            HStack {
                MetricCell(
                    value: workoutManager.paceString,
                    unit: "/500m",
                    color: .orange
                )
                MetricCell(
                    value: "\(workoutManager.strokeRate)",
                    unit: "SPM",
                    color: .yellow
                )
            }
        }
        .padding(.horizontal, 2)
    }

    // MARK: - Page 2: HR, Calories, Stroke Count

    private var metricsPage2: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                    .foregroundColor(.red)
                    .font(.system(size: 18))
                Text("\(workoutManager.heartRate)")
                    .font(.system(size: 36, weight: .bold, design: .monospaced))
                    .foregroundColor(.red)
                Text("BPM")
                    .font(.system(size: 12))
                    .foregroundColor(.red.opacity(0.7))
            }
            .minimumScaleFactor(0.7)

            Divider().background(Color.gray.opacity(0.5))

            HStack {
                MetricCell(
                    value: "\(workoutManager.activeCalories)",
                    unit: "kcal",
                    color: .pink
                )
                MetricCell(
                    value: "\(workoutManager.strokeCount)",
                    unit: "coups",
                    color: .cyan
                )
            }

            HStack {
                MetricCell(
                    value: workoutManager.avgSpeedString,
                    unit: "moy km/h",
                    color: .green.opacity(0.7)
                )
                MetricCell(
                    value: workoutManager.avgPaceString,
                    unit: "moy /500m",
                    color: .orange.opacity(0.7)
                )
            }
        }
        .padding(.horizontal, 2)
    }

    // MARK: - Page 3: Controls

    private var controlsPage: some View {
        VStack(spacing: 10) {
            Text(workoutManager.workoutState == .paused ? "En pause" : "En cours")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(workoutManager.workoutState == .paused ? .yellow : .green)

            Text(workoutManager.elapsedTimeString)
                .font(.system(size: 24, weight: .bold, design: .monospaced))
                .foregroundColor(.white)

            HStack(spacing: 16) {
                if workoutManager.workoutState == .paused {
                    Button {
                        workoutManager.resumeWorkout()
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.black)
                            .frame(width: 52, height: 52)
                            .background(Color.green)
                            .clipShape(Circle())
                    }
                    .buttonStyle(PlainButtonStyle())
                } else {
                    Button {
                        workoutManager.pauseWorkout()
                    } label: {
                        Image(systemName: "pause.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.black)
                            .frame(width: 52, height: 52)
                            .background(Color.yellow)
                            .clipShape(Circle())
                    }
                    .buttonStyle(PlainButtonStyle())
                }

                Button {
                    workoutManager.endWorkout()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 22))
                        .foregroundColor(.black)
                        .frame(width: 52, height: 52)
                        .background(Color.red)
                        .clipShape(Circle())
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }
}

// MARK: - MetricCell

struct MetricCell: View {
    let value: String
    let unit: String
    let color: Color

    var body: some View {
        VStack(spacing: 1) {
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .monospaced))
                .foregroundColor(color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(unit)
                .font(.system(size: 10))
                .foregroundColor(color.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
    }
}
