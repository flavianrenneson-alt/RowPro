import Foundation

struct WeeklyStat: Identifiable {
    let id = UUID()
    let day: String
    let distance: Double
}

final class WorkoutStore: ObservableObject {
    static let shared = WorkoutStore()

    @Published var sessions: [WorkoutSession] = []
    @Published var personalRecords: [PersonalRecord] = []

    private let sessionsFileName = "rowing_sessions.json"
    private let recordsFileName = "personal_records.json"
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    init() {
        loadSessions()
        loadRecords()
    }

    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var sessionsURL: URL {
        documentsURL.appendingPathComponent(sessionsFileName)
    }

    private var recordsURL: URL {
        documentsURL.appendingPathComponent(recordsFileName)
    }

    // MARK: - Sessions

    func save(_ session: WorkoutSession) {
        if let index = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[index] = session
        } else {
            sessions.insert(session, at: 0)
        }
        persistSessions()
        updateRecords(for: session)
    }

    func addSession(_ session: WorkoutSession) {
        save(session)
    }

    func delete(_ session: WorkoutSession) {
        sessions.removeAll { $0.id == session.id }
        persistSessions()
        rebuildRecords()
    }

    func deleteSession(_ session: WorkoutSession) {
        delete(session)
    }

    func delete(at offsets: IndexSet) {
        sessions.remove(atOffsets: offsets)
        persistSessions()
        rebuildRecords()
    }

    func session(for id: UUID) -> WorkoutSession? {
        sessions.first { $0.id == id }
    }

    // MARK: - Statistics

    var totalDistance: Double {
        sessions.reduce(0) { $0 + $1.distance }
    }

    var totalDuration: TimeInterval {
        sessions.reduce(0) { $0 + $1.duration }
    }

    var totalCalories: Double {
        sessions.reduce(0) { $0 + $1.calories }
    }

    var totalSessions: Int {
        sessions.count
    }

    var averageSpeed: Double {
        guard totalDuration > 0 else { return 0 }
        return totalDistance / totalDuration
    }

    var totalDistanceFormatted: String {
        FormatUtils.distanceString(totalDistance)
    }

    var totalDurationFormatted: String {
        FormatUtils.durationString(totalDuration)
    }

    var totalCaloriesFormatted: String {
        FormatUtils.caloriesString(totalCalories)
    }

    var weeklyStats: [WeeklyStat] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dayNames = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"]

        return (0..<7).reversed().map { daysAgo in
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: today)!
            let nextDay = calendar.date(byAdding: .day, value: 1, to: day)!
            let dist = sessions
                .filter { $0.startDate >= day && $0.startDate < nextDay }
                .reduce(0.0) { $0 + $1.distance / 1000.0 }
            let weekday = calendar.component(.weekday, from: day)
            let idx = (weekday + 5) % 7
            return WeeklyStat(day: dayNames[idx], distance: dist)
        }
    }

    // MARK: - Records

    func record(for distance: RaceDistance) -> PersonalRecord? {
        let target = distance.distanceInMeters
        return personalRecords
            .filter { abs($0.distance - target) < 1 }
            .min { $0.time < $1.time }
    }

    func bestPace(for distance: RaceDistance) -> TimeInterval? {
        record(for: distance)?.averagePace
    }

    private func updateRecords(for session: WorkoutSession) {
        guard let raceDistance = session.raceDistance,
              session.distance >= raceDistance.distanceInMeters * 0.98 else { return }

        let target = raceDistance.distanceInMeters
        let existing = personalRecords.first { abs($0.distance - target) < 1 }

        if existing == nil || session.duration < existing!.time {
            personalRecords.removeAll { abs($0.distance - target) < 1 }
            let record = PersonalRecord(
                distance: target,
                time: session.duration,
                date: session.startDate,
                averagePace: session.averagePacePer500m,
                averageSpeed: session.averageSpeed,
                sessionId: session.id
            )
            personalRecords.append(record)
            persistRecords()
        }
    }

    private func rebuildRecords() {
        personalRecords.removeAll()
        for session in sessions {
            updateRecords(for: session)
        }
    }

    // MARK: - Persistence

    private func loadSessions() {
        guard FileManager.default.fileExists(atPath: sessionsURL.path) else { return }
        do {
            let data = try Data(contentsOf: sessionsURL)
            sessions = try decoder.decode([WorkoutSession].self, from: data)
        } catch {
            sessions = []
        }
    }

    private func persistSessions() {
        do {
            let data = try encoder.encode(sessions)
            try data.write(to: sessionsURL, options: .atomic)
        } catch {}
    }

    private func loadRecords() {
        guard FileManager.default.fileExists(atPath: recordsURL.path) else { return }
        do {
            let data = try Data(contentsOf: recordsURL)
            personalRecords = try decoder.decode([PersonalRecord].self, from: data)
        } catch {
            personalRecords = []
        }
    }

    private func persistRecords() {
        do {
            let data = try encoder.encode(personalRecords)
            try data.write(to: recordsURL, options: .atomic)
        } catch {}
    }
}
