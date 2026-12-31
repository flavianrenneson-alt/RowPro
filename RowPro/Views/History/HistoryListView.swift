import SwiftUI

enum HistoryFilter: String, CaseIterable, Identifiable {
    case all = "Tout"
    case week = "Semaine"
    case month = "Mois"

    var id: String { rawValue }
}

struct HistoryListView: View {
    @EnvironmentObject var store: WorkoutStore
    @State private var filter: HistoryFilter = .all

    private var filteredSessions: [WorkoutSession] {
        let now = Date()
        switch filter {
        case .all:
            return store.sessions
        case .week:
            let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: now) ?? now
            return store.sessions.filter { $0.startDate >= weekAgo }
        case .month:
            let monthAgo = Calendar.current.date(byAdding: .month, value: -1, to: now) ?? now
            return store.sessions.filter { $0.startDate >= monthAgo }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Période", selection: $filter) {
                    ForEach(HistoryFilter.allCases) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .pickerStyle(.segmented)
                .padding()

                if filteredSessions.isEmpty {
                    emptyState
                } else {
                    sessionList
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Historique")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 50))
                .foregroundStyle(.secondary)
            Text("Aucune séance")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text("Vos entraînements apparaîtront ici.")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
            Spacer()
        }
    }

    private var sessionList: some View {
        List {
            ForEach(filteredSessions) { session in
                NavigationLink(destination: SessionDetailView(session: session)) {
                    SessionRow(session: session)
                }
            }
            .onDelete(perform: deleteSessions)
        }
        .listStyle(.insetGrouped)
    }

    private func deleteSessions(at offsets: IndexSet) {
        let sessionsToDelete = offsets.map { filteredSessions[$0] }
        for session in sessionsToDelete {
            store.deleteSession(session)
        }
    }
}

struct SessionRow: View {
    let session: WorkoutSession

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(session.startDate, style: .date)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(session.startDate, style: .time)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 16) {
                Label(FormatUtils.distanceString(session.distance) + " km", systemImage: "location.fill")
                    .font(.caption)
                    .foregroundStyle(.blue)

                Label(FormatUtils.durationString(session.duration), systemImage: "timer")
                    .font(.caption)
                    .foregroundStyle(.orange)

                Label(FormatUtils.paceString(session.averagePacePer500m) + " /500m", systemImage: "gauge.medium")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 4)
    }
}
