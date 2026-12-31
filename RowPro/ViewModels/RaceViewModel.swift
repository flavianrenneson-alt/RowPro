import Foundation
import Combine

enum RaceState {
    case idle, racing, finished
}

class RaceViewModel: WorkoutViewModel {
    @Published var selectedDistance: RaceDistance = .m2000
    @Published var customDistanceMeters: Int = 1000
    @Published var raceState: RaceState = .idle
    @Published var progress: Double = 0
    @Published var remainingDistance: Double = 0
    @Published var isNewRecord: Bool = false
    @Published var previousBestPace: TimeInterval?

    private var raceStore: WorkoutStore?
    private var targetDistance: Double {
        selectedDistance.meters(custom: Double(customDistanceMeters))
    }
    private var raceCheckTimer: Timer?

    override func configure(store: WorkoutStore, healthKit: HealthKitService, connectivity: WatchConnectivityService) {
        super.configure(store: store, healthKit: healthKit, connectivity: connectivity)
        self.raceStore = store
    }

    func startRace() {
        previousBestPace = raceStore?.bestPace(for: selectedDistance)
        raceState = .racing
        start()

        raceCheckTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkRaceProgress()
        }
    }

    func cancelRace() {
        raceCheckTimer?.invalidate()
        raceCheckTimer = nil
        stop()
        raceState = .idle
        reset()
    }

    func resetRace() {
        raceState = .idle
        isNewRecord = false
        previousBestPace = nil
        reset()
    }

    private func checkRaceProgress() {
        let target = targetDistance
        guard target > 0 else { return }

        progress = min(distance / target, 1.0)
        remainingDistance = max(target - distance, 0)

        if distance >= target {
            raceCheckTimer?.invalidate()
            raceCheckTimer = nil
            finishRace()
        }
    }

    private func finishRace() {
        stop()

        if let best = previousBestPace {
            isNewRecord = averagePace < best && averagePace > 0
        } else {
            isNewRecord = true
        }

        raceState = .finished
    }
}
