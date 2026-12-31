import Foundation

struct PersonalRecord: Codable, Identifiable {
    let id: UUID
    let distance: Double
    let time: TimeInterval
    let date: Date
    let averagePace: TimeInterval
    let averageSpeed: Double
    let sessionId: UUID

    init(distance: Double, time: TimeInterval, date: Date, averagePace: TimeInterval, averageSpeed: Double, sessionId: UUID) {
        self.id = UUID()
        self.distance = distance
        self.time = time
        self.date = date
        self.averagePace = averagePace
        self.averageSpeed = averageSpeed
        self.sessionId = sessionId
    }

    var formattedTime: String {
        let hours = Int(time) / 3600
        let minutes = (Int(time) % 3600) / 60
        let seconds = Int(time) % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    var formattedPace: String {
        let minutes = Int(averagePace) / 60
        let seconds = Int(averagePace) % 60
        return String(format: "%d:%02d /500m", minutes, seconds)
    }

    var distanceLabel: String {
        if distance >= 1000 {
            return String(format: "%.1f km", distance / 1000)
        }
        return String(format: "%.0f m", distance)
    }
}
