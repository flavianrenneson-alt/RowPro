import Foundation

enum RaceDistance: Codable, Identifiable, Hashable {
    case m250
    case m500
    case m1000
    case m2000
    case m5000
    case custom(Double)

    var id: String { displayName }

    var distanceInMeters: Double {
        switch self {
        case .m250: return 250
        case .m500: return 500
        case .m1000: return 1000
        case .m2000: return 2000
        case .m5000: return 5000
        case .custom(let d): return d
        }
    }

    var meters: Double { distanceInMeters }

    func meters(custom: Double) -> Double {
        if case .custom = self { return custom }
        return distanceInMeters
    }

    var displayName: String {
        switch self {
        case .m250: return "250 m"
        case .m500: return "500 m"
        case .m1000: return "1 000 m"
        case .m2000: return "2 000 m"
        case .m5000: return "5 000 m"
        case .custom(let d):
            if d >= 1000 {
                return String(format: "%.1f km", d / 1000)
            }
            return String(format: "%.0f m", d)
        }
    }

    var label: String { displayName }

    static var presets: [RaceDistance] {
        [.m250, .m500, .m1000, .m2000, .m5000]
    }

    static var allCases: [RaceDistance] {
        [.m250, .m500, .m1000, .m2000, .m5000, .custom(0)]
    }

    static var custom: RaceDistance { .custom(0) }

    static var twoThousand: RaceDistance { .m2000 }
}

struct RaceConfig: Codable, Identifiable {
    let id: UUID
    let distance: RaceDistance
    var targetTime: TimeInterval?

    init(distance: RaceDistance, targetTime: TimeInterval? = nil) {
        self.id = UUID()
        self.distance = distance
        self.targetTime = targetTime
    }
}
