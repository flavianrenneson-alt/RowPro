import SwiftUI

struct RaceModeView: View {
    @EnvironmentObject var store: WorkoutStore
    @EnvironmentObject var healthKit: HealthKitService
    @EnvironmentObject var connectivity: WatchConnectivityService
    @StateObject private var viewModel = RaceViewModel()

    var body: some View {
        NavigationStack {
            ZStack {
                if viewModel.raceState == .idle {
                    raceSetup
                } else if viewModel.raceState == .racing {
                    raceActive
                } else {
                    raceFinished
                }
            }
            .navigationTitle("Course")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                viewModel.configure(store: store, healthKit: healthKit, connectivity: connectivity)
            }
        }
    }

    private var raceSetup: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "flag.checkered")
                    .font(.system(size: 60))
                    .foregroundStyle(.blue.gradient)
                    .padding(.top, 20)

                Text("Choisissez une distance")
                    .font(.title3.weight(.semibold))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(RaceDistance.allCases) { dist in
                        DistanceButton(
                            distance: dist,
                            isSelected: viewModel.selectedDistance == dist,
                            action: { viewModel.selectedDistance = dist }
                        )
                    }
                }
                .padding(.horizontal)

                if case .custom = viewModel.selectedDistance {
                    VStack(spacing: 8) {
                        Text("Distance personnalisée")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        HStack {
                            TextField("Mètres", value: $viewModel.customDistanceMeters, format: .number)
                                .textFieldStyle(.roundedBorder)
                                .keyboardType(.numberPad)
                                .frame(width: 120)
                            Text("m")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let record = store.bestPace(for: viewModel.selectedDistance) {
                    HStack {
                        Image(systemName: "trophy.fill")
                            .foregroundStyle(.yellow)
                        Text("Record : \(FormatUtils.paceString(record)) /500m")
                            .font(.subheadline)
                    }
                    .padding(12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }

                Button(action: { viewModel.startRace() }) {
                    HStack(spacing: 10) {
                        Image(systemName: "flag.fill")
                        Text("Lancer la course")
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
            }
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var raceActive: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "0A1628"), Color(hex: "0F2847")],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Text(viewModel.selectedDistance.label)
                    .font(.headline)
                    .foregroundStyle(.cyan)

                LargeTimerView(elapsed: viewModel.elapsedTime)
                    .foregroundStyle(.white)

                progressBar

                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    WorkoutMetricCard(title: "Distance", value: FormatUtils.distanceString(viewModel.distance), unit: "km")
                    WorkoutMetricCard(title: "Restant", value: String(format: "%.0f", viewModel.remainingDistance), unit: "m")
                    WorkoutMetricCard(title: "Allure", value: FormatUtils.paceString(viewModel.pace500m), unit: "/500m")
                    WorkoutMetricCard(title: "Vitesse", value: String(format: "%.1f", viewModel.speed), unit: "km/h")
                    WorkoutMetricCard(title: "FC", value: "\(viewModel.heartRate)", unit: "bpm", isHighlighted: true, pulseAnimation: viewModel.heartRate > 0)
                    WorkoutMetricCard(title: "Cadence", value: "\(viewModel.strokeRate)", unit: "c/min")
                }
                .padding(.horizontal)

                Spacer()

                Button(action: { viewModel.cancelRace() }) {
                    controlIcon("xmark", color: .red)
                }
                .padding(.bottom, 30)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var progressBar: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white.opacity(0.15))
                    RoundedRectangle(cornerRadius: 6)
                        .fill(
                            LinearGradient(colors: [.cyan, .blue], startPoint: .leading, endPoint: .trailing)
                        )
                        .frame(width: geo.size.width * viewModel.progress)
                        .animation(.easeInOut(duration: 0.3), value: viewModel.progress)
                }
            }
            .frame(height: 12)
            .padding(.horizontal)

            Text(String(format: "%.0f%%", viewModel.progress * 100))
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
        }
    }

    private var raceFinished: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(.yellow.gradient)
                    .padding(.top, 20)

                Text("Course terminée !")
                    .font(.title2.weight(.bold))

                Text(viewModel.selectedDistance.label)
                    .font(.headline)
                    .foregroundStyle(.secondary)

                VStack(spacing: 12) {
                    SummaryRow(label: "Temps", value: FormatUtils.durationString(viewModel.elapsedTime))
                    SummaryRow(label: "Allure moy.", value: FormatUtils.paceString(viewModel.pace500m) + " /500m")
                    SummaryRow(label: "Vitesse moy.", value: String(format: "%.1f km/h", viewModel.averageSpeed))
                    SummaryRow(label: "Vitesse max.", value: String(format: "%.1f km/h", viewModel.maxSpeed))
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal)

                if viewModel.isNewRecord {
                    HStack {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                        Text("Nouveau record !")
                            .font(.headline)
                            .foregroundStyle(.yellow)
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                    }
                    .padding()
                    .background(Color.yellow.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                } else if let bestPace = viewModel.previousBestPace {
                    HStack {
                        Text("Record précédent :")
                            .foregroundStyle(.secondary)
                        Text(FormatUtils.paceString(bestPace) + " /500m")
                            .font(.body.monospaced())
                    }
                }

                Button("Nouvelle course") {
                    viewModel.resetRace()
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .padding(.top)
            }
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
    }

    private func controlIcon(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.title)
            .foregroundStyle(.white)
            .frame(width: 70, height: 70)
            .background(color.gradient, in: Circle())
            .shadow(color: color.opacity(0.4), radius: 8, y: 4)
    }
}

struct DistanceButton: View {
    let distance: RaceDistance
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(distance.displayName)
                    .font(.headline)
                Text({ if case .custom = distance { return "Personnalisée" } else { return "\(Int(distance.distanceInMeters))m" } }())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSelected ? Color.blue.opacity(0.15) : Color(.secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}
