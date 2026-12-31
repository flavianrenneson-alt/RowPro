import Foundation

struct TimeSample: Codable, Identifiable {
    let id: UUID
    let elapsed: TimeInterval
    let value: Double

    init(elapsed: TimeInterval, value: Double) {
        self.id = UUID()
        self.elapsed = elapsed
        self.value = value
    }
}
