import Foundation
import CoreLocation

struct CSVExporter {

    static func export(session: WorkoutSession) -> String {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let hrLookup = Dictionary(grouping: session.heartRatePoints) { Int($0.timestamp.timeIntervalSince1970) }
        let srLookup = Dictionary(grouping: session.strokeRatePoints) { Int($0.timestamp.timeIntervalSince1970) }

        var lines = [String]()
        lines.append("timestamp,latitude,longitude,altitude,speed,heartRate,strokeRate,distance,pace")

        var cumulativeDistance: Double = 0
        var prevLocation: CLLocation?

        for point in session.locationPoints {
            let loc = point.clLocation
            if let prev = prevLocation {
                cumulativeDistance += loc.distance(from: prev)
            }
            prevLocation = loc

            let key = Int(point.timestamp.timeIntervalSince1970)
            let ts = df.string(from: point.timestamp)
            let lat = String(format: "%.7f", point.latitude)
            let lon = String(format: "%.7f", point.longitude)
            let alt = String(format: "%.1f", point.altitude)
            let spd = String(format: "%.2f", point.speed)
            let hr = hrLookup[key]?.last.map { String(format: "%.0f", $0.bpm) } ?? ""
            let sr = srLookup[key]?.last.map { String(format: "%.1f", $0.strokesPerMinute) } ?? ""
            let dist = String(format: "%.1f", cumulativeDistance)
            let pace: String
            if point.speed > 0.1 {
                let paceSeconds = 500.0 / point.speed
                let m = Int(paceSeconds) / 60
                let s = Int(paceSeconds) % 60
                pace = String(format: "%d:%02d", m, s)
            } else {
                pace = ""
            }
            lines.append("\(ts),\(lat),\(lon),\(alt),\(spd),\(hr),\(sr),\(dist),\(pace)")
        }

        return lines.joined(separator: "\n")
    }
}
