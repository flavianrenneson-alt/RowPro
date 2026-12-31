import SwiftUI

struct SessionDetailView: View {
    let session: WorkoutSession
    @State private var showExportSheet = false
    @State private var selectedExportFormat: ExportFormat?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                dateHeader
                statsSection
                mapSection
                chartsSection
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Détails")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    ForEach(ExportFormat.allCases) { format in
                        Button(action: { selectedExportFormat = format }) {
                            Label(format.rawValue.uppercased(), systemImage: "square.and.arrow.up")
                        }
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .sheet(item: $selectedExportFormat) { format in
            ExportShareSheet(session: session, format: format)
        }
    }

    private var dateHeader: some View {
        VStack(spacing: 4) {
            Text(session.startDate, format: .dateTime.weekday(.wide).day().month(.wide).year())
                .font(.headline)
            Text(session.startDate, format: .dateTime.hour().minute())
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let raceDistance = session.raceDistance {
                Text("Course \(raceDistance.displayName)")
                    .font(.caption)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.blue.opacity(0.15), in: Capsule())
                    .foregroundStyle(.blue)
            }
        }
    }

    private var statsSection: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                DetailStat(title: "Distance", value: FormatUtils.distanceString(session.distance), unit: "km")
                DetailStat(title: "Durée", value: FormatUtils.durationString(session.duration), unit: "")
                DetailStat(title: "Vitesse moy.", value: String(format: "%.1f", session.averageSpeed), unit: "km/h")
                DetailStat(title: "Vitesse max.", value: String(format: "%.1f", session.maxSpeed), unit: "km/h")
                DetailStat(title: "Allure moy.", value: FormatUtils.paceString(session.averagePacePer500m), unit: "/500m")
                DetailStat(title: "Calories", value: String(format: "%.0f", session.calories), unit: "kcal")
            }

            if session.averageHeartRate > 0 || session.averageStrokeRate > 0 {
                Divider()
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    if session.averageHeartRate > 0 {
                        DetailStat(title: "FC moy.", value: String(format: "%.0f", session.averageHeartRate), unit: "bpm")
                        DetailStat(title: "FC max.", value: String(format: "%.0f", session.maxHeartRate), unit: "bpm")
                    }
                    if session.averageStrokeRate > 0 {
                        DetailStat(title: "Cadence moy.", value: String(format: "%.0f", session.averageStrokeRate), unit: "c/min")
                    }
                }
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private var mapSection: some View {
        if !session.locationPoints.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Parcours")
                    .font(.headline)

                SessionMapView(locationPoints: session.locationPoints)
                    .frame(height: 250)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private var chartsSection: some View {
        SessionChartsView(session: session)
    }
}

struct DetailStat: View {
    let title: String
    let value: String
    let unit: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(.body, design: .monospaced, weight: .semibold))
            if !unit.isEmpty {
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

struct ExportShareSheet: View {
    let session: WorkoutSession
    let format: ExportFormat
    @Environment(\.dismiss) private var dismiss
    @State private var exportURL: URL?
    @State private var showShareSheet = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(.blue)

                Text("Export \(format.rawValue.uppercased())")
                    .font(.title3.weight(.semibold))

                if let url = exportURL {
                    ShareLink(item: url) {
                        Label("Partager", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.blue, in: RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal)
                } else {
                    ProgressView("Génération...")
                }
            }
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Fermer") { dismiss() }
                }
            }
            .task {
                exportURL = try? ExportService.shared.export(session: session, format: format)
            }
        }
    }
}
