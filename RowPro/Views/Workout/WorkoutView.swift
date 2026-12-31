import SwiftUI

struct WorkoutView: View {
    @EnvironmentObject var store: WorkoutStore
    @EnvironmentObject var healthKit: HealthKitService
    @EnvironmentObject var connectivity: WatchConnectivityService
    @StateObject private var viewModel = WorkoutViewModel()

    var body: some View {
        NavigationStack {
            ZStack {
                backgroundGradient

                VStack(spacing: 0) {
                    switch viewModel.state {
                    case .idle:
                        idleView
                    case .active, .paused:
                        activeView
                    case .finished:
                        finishedView
                    }
                }
            }
            .navigationTitle("Entraînement")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                viewModel.configure(store: store, healthKit: healthKit, connectivity: connectivity)
            }
        }
    }

    private var backgroundGradient: some View {
        LinearGradient(
            colors: viewModel.state == .idle
                ? [Color(.systemBackground), Color(.systemBackground)]
                : [Color(hex: "0A1628"), Color(hex: "0F2847")],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var idleView: some View {
        VStack(spacing: 30) {
            Spacer()

            Image(systemName: "figure.rowing")
                .font(.system(size: 80))
                .foregroundStyle(
                    LinearGradient(colors: [.blue, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing)
                )

            Text("Prêt à ramer ?")
                .font(.title2.weight(.semibold))

            Text("Attachez votre Apple Watch pour le suivi de la fréquence cardiaque et de la cadence.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            if connectivity.isWatchReachable {
                Label("Apple Watch connectée", systemImage: "applewatch.radiowaves.left.and.right")
                    .font(.caption)
                    .foregroundStyle(.green)
            } else {
                Label("Apple Watch non connectée", systemImage: "applewatch.slash")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Spacer()

            Button(action: { viewModel.start() }) {
                HStack(spacing: 12) {
                    Image(systemName: "play.fill")
                    Text("Démarrer")
                        .font(.title3.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(colors: [.blue, .cyan], startPoint: .leading, endPoint: .trailing)
                )
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding(.horizontal, 40)
            .padding(.bottom, 40)
        }
    }

    private var activeView: some View {
        VStack(spacing: 16) {
            LargeTimerView(elapsed: viewModel.elapsedTime)
                .foregroundStyle(.white)

            metricsGrid
                .padding(.horizontal)

            Spacer()

            controlButtons
                .padding(.bottom, 30)
        }
        .preferredColorScheme(.dark)
    }

    private var metricsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 12) {
            WorkoutMetricCard(
                title: "Distance",
                value: FormatUtils.distanceString(viewModel.distance),
                unit: "km"
            )
            WorkoutMetricCard(
                title: "Vitesse",
                value: String(format: "%.1f", viewModel.speed),
                unit: "km/h"
            )
            WorkoutMetricCard(
                title: "Allure",
                value: FormatUtils.paceString(viewModel.pace500m),
                unit: "/500m"
            )
            WorkoutMetricCard(
                title: "FC",
                value: "\(viewModel.heartRate)",
                unit: "bpm",
                isHighlighted: true,
                pulseAnimation: viewModel.heartRate > 0
            )
            WorkoutMetricCard(
                title: "Cadence",
                value: "\(viewModel.strokeRate)",
                unit: "c/min"
            )
            WorkoutMetricCard(
                title: "Calories",
                value: "\(viewModel.calories)",
                unit: "kcal"
            )
        }
    }

    private var controlButtons: some View {
        HStack(spacing: 24) {
            if viewModel.state == .active {
                Button(action: { viewModel.pause() }) {
                    controlIcon("pause.fill", color: .orange)
                }

                Button(action: { viewModel.stop() }) {
                    controlIcon("stop.fill", color: .red)
                }
            } else if viewModel.state == .paused {
                Button(action: { viewModel.resume() }) {
                    controlIcon("play.fill", color: .green)
                }

                Button(action: { viewModel.stop() }) {
                    controlIcon("stop.fill", color: .red)
                }
            }
        }
    }

    private func controlIcon(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.title)
            .foregroundStyle(.white)
            .frame(width: 70, height: 70)
            .background(color.gradient, in: Circle())
            .shadow(color: color.opacity(0.4), radius: 8, y: 4)
    }

    private var finishedView: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.green)

            Text("Séance terminée !")
                .font(.title2.weight(.bold))

            if let summary = viewModel.sessionSummary {
                VStack(spacing: 12) {
                    SummaryRow(label: "Distance", value: FormatUtils.distanceString(summary.distance) + " km")
                    SummaryRow(label: "Durée", value: FormatUtils.durationString(summary.duration))
                    SummaryRow(label: "Vitesse moy.", value: String(format: "%.1f km/h", summary.averageSpeed))
                    SummaryRow(label: "Allure moy.", value: FormatUtils.paceString(summary.averagePace) + " /500m")
                    if summary.averageHeartRate > 0 {
                        SummaryRow(label: "FC moy.", value: "\(summary.averageHeartRate) bpm")
                    }
                    if summary.averageStrokeRate > 0 {
                        SummaryRow(label: "Cadence moy.", value: "\(summary.averageStrokeRate) c/min")
                    }
                    SummaryRow(label: "Calories", value: "\(summary.calories) kcal")
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal)
            }

            Button("Terminer") {
                viewModel.reset()
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .padding(.top)
        }
    }
}

struct SummaryRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.body.monospaced().weight(.medium))
        }
    }
}
