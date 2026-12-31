import Foundation
import HealthKit
import CoreLocation
import Combine
import WatchConnectivity

struct LastSessionSummary {
    let dateString: String
    let distanceString: String
    let durationString: String
}

enum WorkoutState {
    case notStarted
    case active
    case paused
    case ended
}

final class WatchWorkoutManager: NSObject, ObservableObject {

    // MARK: - Published Properties

    @Published var heartRate: Int = 0
    @Published var avgHeartRate: Int = 0
    @Published var maxHeartRate: Int = 0
    @Published var distance: Double = 0           // meters
    @Published var activeCalories: Int = 0
    @Published var elapsedTime: TimeInterval = 0
    @Published var strokeRate: Int = 0
    @Published var strokeCount: Int = 0
    @Published var currentSpeed: Double = 0       // m/s
    @Published var avgSpeed: Double = 0           // m/s
    @Published var maxSpeed: Double = 0           // m/s
    @Published var workoutState: WorkoutState = .notStarted
    @Published var showWorkoutView: Bool = false
    @Published var showSummaryView: Bool = false
    @Published var lastSessionSummary: LastSessionSummary?

    // MARK: - Computed Display Strings

    var elapsedTimeString: String {
        let h = Int(elapsedTime) / 3600
        let m = (Int(elapsedTime) % 3600) / 60
        let s = Int(elapsedTime) % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }

    var distanceString: String {
        String(format: "%.2f", distance / 1000.0)
    }

    var currentSpeedString: String {
        String(format: "%.1f", currentSpeed * 3.6)
    }

    var avgSpeedString: String {
        String(format: "%.1f", avgSpeed * 3.6)
    }

    var paceString: String {
        formatPace(speedMs: currentSpeed)
    }

    var avgPaceString: String {
        formatPace(speedMs: avgSpeed)
    }

    var avgStrokeRate: Int {
        guard elapsedTime > 10, strokeCount > 0 else { return 0 }
        return Int(Double(strokeCount) / (elapsedTime / 60.0))
    }

    // MARK: - Private Properties

    private let healthStore = HKHealthStore()
    private var workoutSession: HKWorkoutSession?
    private var workoutBuilder: HKLiveWorkoutBuilder?
    private let strokeDetector = WatchStrokeDetector()
    private let locationManager = CLLocationManager()

    private var sessionStartDate: Date?
    private var timer: Timer?
    private var pauseDate: Date?
    private var totalPausedTime: TimeInterval = 0
    private var cancellables = Set<AnyCancellable>()

    private var heartRateSamples: [Int] = []
    private var lastLocation: CLLocation?
    private var locations: [[String: Double]] = []
    private var syncTimer: Timer?

    // MARK: - Init

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.activityType = .otherNavigation

        strokeDetector.$strokeRate
            .receive(on: DispatchQueue.main)
            .assign(to: &$strokeRate)

        strokeDetector.$strokeCount
            .receive(on: DispatchQueue.main)
            .assign(to: &$strokeCount)
    }

    // MARK: - HealthKit Authorization

    func requestAuthorization() {
        let typesToShare: Set<HKSampleType> = [
            HKObjectType.workoutType()
        ]

        let typesToRead: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!,
            HKObjectType.workoutType()
        ]

        healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead) { _, _ in }
    }

    // MARK: - Workout Control

    func startWorkout() {
        guard workoutState == .notStarted else { return }

        let config = HKWorkoutConfiguration()
        config.activityType = .rowing
        config.locationType = .outdoor

        do {
            workoutSession = try HKWorkoutSession(healthStore: healthStore, configuration: config)
            workoutBuilder = workoutSession?.associatedWorkoutBuilder()
        } catch {
            print("Failed to create workout session: \(error)")
            return
        }

        workoutSession?.delegate = self
        workoutBuilder?.delegate = self
        workoutBuilder?.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: config)

        let startDate = Date()
        sessionStartDate = startDate
        workoutSession?.startActivity(with: startDate)
        workoutBuilder?.beginCollection(withStart: startDate) { _, _ in }

        workoutState = .active
        showWorkoutView = true

        strokeDetector.start()
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()

        startTimer()
        startSyncTimer()
    }

    func pauseWorkout() {
        guard workoutState == .active else { return }
        workoutState = .paused
        pauseDate = Date()
        workoutSession?.pause()
        strokeDetector.pause()
        locationManager.stopUpdatingLocation()
        stopTimer()

        let handler = WatchConnectivityHandler()
        handler.activate()
        handler.sendWorkoutStateChange(state: "paused")
    }

    func resumeWorkout() {
        guard workoutState == .paused else { return }
        if let pd = pauseDate {
            totalPausedTime += Date().timeIntervalSince(pd)
        }
        workoutState = .active
        pauseDate = nil
        workoutSession?.resume()
        strokeDetector.resume()
        locationManager.startUpdatingLocation()
        startTimer()

        let handler = WatchConnectivityHandler()
        handler.activate()
        handler.sendWorkoutStateChange(state: "resumed")
    }

    func endWorkout() {
        guard workoutState == .active || workoutState == .paused else { return }
        workoutState = .ended
        showWorkoutView = false

        workoutSession?.end()
        strokeDetector.stop()
        locationManager.stopUpdatingLocation()
        stopTimer()
        stopSyncTimer()

        workoutBuilder?.endCollection(withEnd: Date()) { [weak self] _, _ in
            self?.workoutBuilder?.finishWorkout { [weak self] workout, _ in
                DispatchQueue.main.async {
                    self?.saveLastSession()
                    self?.sendSessionToPhone()
                    self?.showSummaryView = true
                }
            }
        }
    }

    func resetWorkout() {
        workoutState = .notStarted
        heartRate = 0
        avgHeartRate = 0
        maxHeartRate = 0
        distance = 0
        activeCalories = 0
        elapsedTime = 0
        strokeRate = 0
        strokeCount = 0
        currentSpeed = 0
        avgSpeed = 0
        maxSpeed = 0
        heartRateSamples.removeAll()
        locations.removeAll()
        lastLocation = nil
        totalPausedTime = 0
        pauseDate = nil
        showSummaryView = false
    }

    // MARK: - Timer

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, let start = self.sessionStartDate else { return }
            let raw = Date().timeIntervalSince(start)
            let paused = self.totalPausedTime + (self.pauseDate.map { Date().timeIntervalSince($0) } ?? 0)
            self.elapsedTime = max(0, raw - paused)

            if self.elapsedTime > 0 && self.distance > 0 {
                self.avgSpeed = self.distance / self.elapsedTime
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Sync Timer

    private func startSyncTimer() {
        syncTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.sendRealtimeToPhone()
        }
    }

    private func stopSyncTimer() {
        syncTimer?.invalidate()
        syncTimer = nil
    }

    private func sendRealtimeToPhone() {
        guard WCSession.default.isReachable else { return }

        var msg: [String: Any] = [
            "type": "realtimeUpdate",
            "heartRate": heartRate,
            "distance": distance,
            "speed": currentSpeed,
            "pace": currentSpeed > 0 ? 500.0 / currentSpeed : 0,
            "strokeRate": strokeRate,
            "strokeCount": strokeCount,
            "calories": activeCalories,
            "elapsedTime": elapsedTime,
            "timestamp": Date().timeIntervalSince1970
        ]

        if let loc = lastLocation {
            msg["latitude"] = loc.coordinate.latitude
            msg["longitude"] = loc.coordinate.longitude
        }

        WCSession.default.sendMessage(msg, replyHandler: nil) { _ in }
    }

    // MARK: - Session Persistence

    private func saveLastSession() {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short

        lastSessionSummary = LastSessionSummary(
            dateString: formatter.string(from: Date()),
            distanceString: distanceString,
            durationString: elapsedTimeString
        )
    }

    private func sendSessionToPhone() {
        guard WCSession.default.activationState == .activated else { return }

        let summary: [String: Any] = [
            "type": "sessionComplete",
            "date": Date().timeIntervalSince1970,
            "distance": distance,
            "duration": elapsedTime,
            "avgSpeed": avgSpeed,
            "maxSpeed": maxSpeed,
            "avgHeartRate": avgHeartRate,
            "maxHeartRate": maxHeartRate,
            "calories": activeCalories,
            "strokeCount": strokeCount,
            "avgStrokeRate": avgStrokeRate,
            "locations": locations
        ]

        WCSession.default.transferUserInfo(summary)
    }

    // MARK: - Helpers

    private func formatPace(speedMs: Double) -> String {
        guard speedMs > 0.1 else { return "--:--" }
        let secondsPer500m = 500.0 / speedMs
        let minutes = Int(secondsPer500m) / 60
        let seconds = Int(secondsPer500m) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - HKWorkoutSessionDelegate

extension WatchWorkoutManager: HKWorkoutSessionDelegate {
    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        // State managed internally
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        print("Workout session failed: \(error)")
    }
}

// MARK: - HKLiveWorkoutBuilderDelegate

extension WatchWorkoutManager: HKLiveWorkoutBuilderDelegate {
    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        for type in collectedTypes {
            guard let quantityType = type as? HKQuantityType else { continue }

            switch quantityType {
            case HKQuantityType.quantityType(forIdentifier: .heartRate):
                if let stats = workoutBuilder.statistics(for: quantityType) {
                    let bpmUnit = HKUnit.count().unitDivided(by: .minute())
                    DispatchQueue.main.async {
                        if let recent = stats.mostRecentQuantity() {
                            self.heartRate = Int(recent.doubleValue(for: bpmUnit))
                            self.heartRateSamples.append(self.heartRate)
                        }
                        if let avg = stats.averageQuantity() {
                            self.avgHeartRate = Int(avg.doubleValue(for: bpmUnit))
                        }
                        if let max = stats.maximumQuantity() {
                            self.maxHeartRate = Int(max.doubleValue(for: bpmUnit))
                        }
                    }
                }

            case HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned):
                if let stats = workoutBuilder.statistics(for: quantityType) {
                    DispatchQueue.main.async {
                        if let sum = stats.sumQuantity() {
                            self.activeCalories = Int(sum.doubleValue(for: .kilocalorie()))
                        }
                    }
                }

            case HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning):
                if let stats = workoutBuilder.statistics(for: quantityType) {
                    DispatchQueue.main.async {
                        if let sum = stats.sumQuantity() {
                            self.distance = sum.doubleValue(for: .meter())
                        }
                    }
                }

            default:
                break
            }
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension WatchWorkoutManager: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let location = locs.last, workoutState == .active else { return }

        let speed = max(0, location.speed)
        DispatchQueue.main.async {
            self.currentSpeed = speed
            if speed > self.maxSpeed {
                self.maxSpeed = speed
            }
        }

        locations.append([
            "lat": location.coordinate.latitude,
            "lon": location.coordinate.longitude,
            "alt": location.altitude,
            "speed": speed,
            "time": location.timestamp.timeIntervalSince1970
        ])

        lastLocation = location
    }
}
