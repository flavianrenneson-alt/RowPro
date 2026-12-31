import Foundation

enum FormatUtils {

    static func distanceString(_ meters: Double) -> String {
        String(format: "%.2f", meters / 1000.0)
    }

    static func durationString(_ seconds: TimeInterval) -> String {
        let h = Int(seconds) / 3600
        let m = (Int(seconds) % 3600) / 60
        let s = Int(seconds) % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    static func paceString(_ secondsPer500m: TimeInterval) -> String {
        guard secondsPer500m > 0, secondsPer500m.isFinite, secondsPer500m < 3600 else { return "--:--" }
        let m = Int(secondsPer500m) / 60
        let s = Int(secondsPer500m) % 60
        return String(format: "%d:%02d", m, s)
    }

    static func shortDuration(_ seconds: Double) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return String(format: "%d:%02d", m, s)
    }

    static func speedString(_ metersPerSecond: Double) -> String {
        String(format: "%.1f", metersPerSecond * 3.6)
    }

    static func caloriesString(_ calories: Double) -> String {
        String(format: "%.0f", calories)
    }
}
