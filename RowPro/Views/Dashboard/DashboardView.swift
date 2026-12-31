import SwiftUI
import Charts

struct DashboardView: View {
    @EnvironmentObject var store: WorkoutStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    statsGrid
                    recordsSection
                    weeklyChart
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("RowPro")
        }
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
            StatCard(title: "Distance", value: store.totalDistanceFormatted, unit: "km", icon: "location.fill", gradient: [.blue, .cyan])
            StatCard(title: "Séances", value: "\(store.sessions.count)", unit: "", icon: "figure.rowing", gradient: [.indigo, .purple])
            StatCard(title: "Temps total", value: store.totalDurationFormatted, unit: "", icon: "timer", gradient: [.orange, .red])
            StatCard(title: "Calories", value: store.totalCaloriesFormatted, unit: "kcal", icon: "flame.fill", gradient: [.pink, .red])
        }
    }

    private var recordsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Records personnels")
                .font(.headline)
                .foregroundStyle(.primary)

            VStack(spacing: 8) {
                ForEach(RaceDistance.allCases) { distance in
                    if let record = store.bestPace(for: distance) {
                        RecordRow(distance: distance, pace: record)
                    }
                }
            }
            .padding()
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    @ViewBuilder
    private var weeklyChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Activité hebdomadaire")
                .font(.headline)

            if #available(iOS 16.0, *) {
                Chart(store.weeklyStats) { stat in
                    BarMark(
                        x: .value("Jour", stat.day),
                        y: .value("Distance", stat.distance)
                    )
                    .foregroundStyle(
                        LinearGradient(colors: [.blue, .cyan], startPoint: .bottom, endPoint: .top)
                    )
                    .cornerRadius(6)
                }
                .frame(height: 180)
                .chartYAxisLabel("km")
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let unit: String
    let icon: String
    let gradient: [Color]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(
                        LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                Spacer()
            }

            Text(value)
                .font(.system(.title, design: .rounded, weight: .bold))
                .foregroundStyle(.primary)

            HStack(spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !unit.isEmpty {
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text(unit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct RecordRow: View {
    let distance: RaceDistance
    let pace: TimeInterval

    var body: some View {
        HStack {
            Text(distance.displayName)
                .font(.subheadline.weight(.medium))
            Spacer()
            Text(FormatUtils.paceString(pace))
                .font(.subheadline.monospaced())
                .foregroundStyle(.blue)
            Text("/500m")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
