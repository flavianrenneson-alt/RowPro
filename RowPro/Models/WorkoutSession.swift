import Foundation
import CoreLocation

struct WorkoutSession: Codable, Identifiable {
    let id: UUID
    let startDate: Date
    var endDate: Date?
    var duration: TimeInterval
    var distance: Double
    var maxSpeed: Double
    var maxHeartRate: Double
    var calories: Double
    var elevationGain: Double

    var locationPoints: [LocationPoint]
    var heartRatePoints: [HeartRatePoint]
    var speedPoints: [SpeedPoint]
    var strokeRatePoints: [StrokeRatePoint]
    var altitudePoints: [AltitudePoint]
    var pacePoints: [PacePoint]

    var raceDistance: RaceDistance?

    var speedSamples: [TimeSample]
    var heartRateSamples: [TimeSample]
    var strokeRateSamples: [TimeSample]
    var paceSamples: [TimeSample]
    var altitudeSamples: [TimeSample]

    init(startDate: Date = .now, raceDistance: RaceDistance? = nil) {
        self.id = UUID()
        self.startDate = startDate
        self.duration = 0
        self.distance = 0
        self.maxSpeed = 0
        self.maxHeartRate = 0
        self.calories = 0
        self.elevationGain = 0
        self.locationPoints = []
        self.heartRatePoints = []
        self.speedPoints = []
        self.strokeRatePoints = []
        self.altitudePoints = []
        self.pacePoints = []
        self.raceDistance = raceDistance
        self.speedSamples = []
        self.heartRateSamples = []
        self.strokeRateSamples = []
        self.paceSamples = []
        self.altitudeSamples = []
    }

    var name: String {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        return "Aviron \(df.string(from: startDate))"
    }

    var averagePace: TimeInterval { averagePacePer500m }

    var averageSpeed: Double {
        guard duration > 0 else { return 0 }
        return distance / duration
    }

    var averagePacePer500m: TimeInterval {
        guard averageSpeed > 0 else { return 0 }
        return 500.0 / averageSpeed
    }

    var averageHeartRate: Double {
        guard !heartRatePoints.isEmpty else { return 0 }
        return heartRatePoints.map(\.bpm).reduce(0, +) / Double(heartRatePoints.count)
    }

    var averageStrokeRate: Double {
        guard !strokeRatePoints.isEmpty else { return 0 }
        return strokeRatePoints.map(\.strokesPerMinute).reduce(0, +) / Double(strokeRatePoints.count)
    }

    var formattedDuration: String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        let seconds = Int(duration) % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    var formattedDistance: String {
        if distance >= 1000 {
            return String(format: "%.2f km", distance / 1000)
        }
        return String(format: "%.0f m", distance)
    }

    var formattedAveragePace: String {
        let pace = averagePacePer500m
        guard pace > 0, pace.isFinite else { return "--:--" }
        let minutes = Int(pace) / 60
        let seconds = Int(pace) % 60
        return String(format: "%d:%02d /500m", minutes, seconds)
    }

    var formattedAverageSpeed: String {
        String(format: "%.1f m/s", averageSpeed)
    }

    var formattedMaxSpeed: String {
        String(format: "%.1f m/s", maxSpeed)
    }

    var formattedCalories: String {
        String(format: "%.0f kcal", calories)
    }

    var routeCoordinates: [CLLocationCoordinate2D] {
        locationPoints.map(\.coordinate)
    }

    var startCoordinate: CLLocationCoordinate2D? {
        locationPoints.first?.coordinate
    }

    var endCoordinate: CLLocationCoordinate2D? {
        locationPoints.last?.coordinate
    }

    var isRace: Bool {
        raceDistance != nil
    }

    mutating func addLocation(_ location: CLLocation) {
        let point = LocationPoint(from: location)
        if let last = locationPoints.last {
            let lastLoc = last.clLocation
            let segmentDistance = location.distance(from: lastLoc)
            if segmentDistance > 0.5 && segmentDistance < 100 {
                distance += segmentDistance
            }
            let altDiff = location.altitude - lastLoc.altitude
            if altDiff > 0 {
                elevationGain += altDiff
            }
        }
        locationPoints.append(point)
        let speed = max(location.speed, 0)
        if speed > maxSpeed {
            maxSpeed = speed
        }
        speedPoints.append(SpeedPoint(timestamp: location.timestamp, speed: speed))
        if speed > 0 {
            pacePoints.append(PacePoint(timestamp: location.timestamp, pacePer500m: 500.0 / speed))
        }
        altitudePoints.append(AltitudePoint(timestamp: location.timestamp, altitude: location.altitude))
    }

    mutating func addHeartRate(_ bpm: Double, at timestamp: Date = .now) {
        heartRatePoints.append(HeartRatePoint(timestamp: timestamp, bpm: bpm))
        if bpm > maxHeartRate {
            maxHeartRate = bpm
        }
    }

    mutating func addStrokeRate(_ spm: Double, at timestamp: Date = .now) {
        strokeRatePoints.append(StrokeRatePoint(timestamp: timestamp, strokesPerMinute: spm))
    }
}
