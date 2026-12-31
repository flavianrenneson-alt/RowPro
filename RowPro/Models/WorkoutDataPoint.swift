import Foundation

struct HeartRatePoint: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let bpm: Double

    init(timestamp: Date = .now, bpm: Double) {
        self.id = UUID()
        self.timestamp = timestamp
        self.bpm = bpm
    }
}

struct SpeedPoint: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let speed: Double

    init(timestamp: Date = .now, speed: Double) {
        self.id = UUID()
        self.timestamp = timestamp
        self.speed = speed
    }

    var pacePer500m: TimeInterval {
        guard speed > 0 else { return 0 }
        return 500.0 / speed
    }
}

struct StrokeRatePoint: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let strokesPerMinute: Double

    init(timestamp: Date = .now, strokesPerMinute: Double) {
        self.id = UUID()
        self.timestamp = timestamp
        self.strokesPerMinute = strokesPerMinute
    }
}

struct AltitudePoint: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let altitude: Double

    init(timestamp: Date = .now, altitude: Double) {
        self.id = UUID()
        self.timestamp = timestamp
        self.altitude = altitude
    }
}

struct PacePoint: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let pacePer500m: TimeInterval

    init(timestamp: Date = .now, pacePer500m: TimeInterval) {
        self.id = UUID()
        self.timestamp = timestamp
        self.pacePer500m = pacePer500m
    }

    var formattedPace: String {
        let minutes = Int(pacePer500m) / 60
        let seconds = Int(pacePer500m) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
