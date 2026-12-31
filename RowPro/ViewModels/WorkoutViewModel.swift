import Foundation
import Combine
import CoreLocation

enum WorkoutState {
    case idle, active, paused, finished
}

class WorkoutViewModel: ObservableObject {
    @Published var state: WorkoutState = .idle
    @Published var elapsedTime: TimeInterval = 0
    @Published var distance: Double = 0
    @Published var speed: Double = 0
    @Published var averageSpeed: Double = 0
    @Published var maxSpeed: Double = 0
    @Published var pace500m: TimeInterval = 0
    @Published var averagePace: TimeInterval = 0
    @Published var heartRate: Int = 0
    @Published var averageHeartRate: Int = 0
    @Published var maxHeartRate: Int = 0
    @Published var strokeRate: Int = 0
    @Published var averageStrokeRate: Int = 0
    @Published var calories: Int = 0
    @Published var altitude: Double = 0
    @Published var elevationGain: Double = 0

    @Published var sessionSummary: SessionSummary?

    private var store: WorkoutStore?
    private var healthKit: HealthKitService?
    private var connectivity: WatchConnectivityService?

    private var locationService: LocationService?
    private var strokeDetector: StrokeDetector?

    private var timer: Timer?
    private var startDate: Date?
    private var pauseDate: Date?
    private var totalPausedDuration: TimeInterval = 0

    private var locationPoints: [LocationPoint] = []
    private var speedSamples: [TimeSample] = []
    private var heartRateSamples: [TimeSample] = []
    private var strokeRateSamples: [TimeSample] = []
    private var paceSamples: [TimeSample] = []
    private var altitudeSamples: [TimeSample] = []

    private var cancellables = Set<AnyCancellable>()
    private var previousLocation: CLLocation?
    private var heartRateSum: Double = 0
    private var heartRateCount: Int = 0
    private var strokeRateSum: Double = 0
    private var strokeRateCount: Int = 0
    private var sampleInterval: TimeInterval = 2.0
    private var lastSampleTime: TimeInterval = 0

    func configure(store: WorkoutStore, healthKit: HealthKitService, connectivity: WatchConnectivityService) {
        self.store = store
        self.healthKit = healthKit
        self.connectivity = connectivity

        connectivity.$heartRate
            .receive(on: DispatchQueue.main)
            .sink { [weak self] hr in
                guard let self, self.state == .active, hr > 0 else { return }
                self.heartRate = hr
                self.heartRateSum += Double(hr)
                self.heartRateCount += 1
                self.averageHeartRate = Int(self.heartRateSum / Double(self.heartRateCount))
                if hr > self.maxHeartRate { self.maxHeartRate = hr }
            }
            .store(in: &cancellables)

        connectivity.$strokeRate
            .receive(on: DispatchQueue.main)
            .sink { [weak self] sr in
                guard let self, self.state == .active, sr > 0 else { return }
                self.strokeRate = sr
                self.strokeRateSum += Double(sr)
                self.strokeRateCount += 1
                self.averageStrokeRate = Int(self.strokeRateSum / Double(self.strokeRateCount))
            }
            .store(in: &cancellables)

        connectivity.$watchCalories
            .receive(on: DispatchQueue.main)
            .sink { [weak self] cal in
                guard let self, self.state == .active else { return }
                self.calories = cal
            }
            .store(in: &cancellables)
    }

    func start() {
        guard state == .idle else { return }

        startDate = Date()
        totalPausedDuration = 0
        previousLocation = nil
        locationPoints = []
        speedSamples = []
        heartRateSamples = []
        strokeRateSamples = []
        paceSamples = []
        altitudeSamples = []
        heartRateSum = 0
        heartRateCount = 0
        strokeRateSum = 0
        strokeRateCount = 0
        lastSampleTime = 0
        sessionSummary = nil

        distance = 0
        speed = 0
        averageSpeed = 0
        maxSpeed = 0
        pace500m = 0
        averagePace = 0
        heartRate = 0
        averageHeartRate = 0
        maxHeartRate = 0
        strokeRate = 0
        averageStrokeRate = 0
        calories = 0
        altitude = 0
        elevationGain = 0
        elapsedTime = 0

        locationService = LocationService()
        locationService?.onLocationUpdate = { [weak self] location in
            self?.handleLocation(location)
        }
        locationService?.start()

        strokeDetector = StrokeDetector()
        strokeDetector?.onStrokeRateUpdate = { [weak self] rate in
            DispatchQueue.main.async {
                guard let self, self.state == .active else { return }
                self.strokeRate = rate
                self.strokeRateSum += Double(rate)
                self.strokeRateCount += 1
                self.averageStrokeRate = Int(self.strokeRateSum / Double(self.strokeRateCount))
            }
        }
        strokeDetector?.start()

        healthKit?.startWorkout()
        connectivity?.sendCommand(.start)

        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.tick()
        }

        state = .active
    }

    func pause() {
        guard state == .active else { return }
        pauseDate = Date()
        timer?.invalidate()
        locationService?.stop()
        strokeDetector?.stop()
        connectivity?.sendCommand(.pause)
        state = .paused
    }

    func resume() {
        guard state == .paused, let pauseDate else { return }
        totalPausedDuration += Date().timeIntervalSince(pauseDate)
        self.pauseDate = nil

        locationService?.start()
        strokeDetector?.start()
        connectivity?.sendCommand(.resume)

        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.tick()
        }

        state = .active
    }

    func stop() {
        guard state == .active || state == .paused else { return }

        timer?.invalidate()
        timer = nil
        locationService?.stop()
        strokeDetector?.stop()

        healthKit?.endWorkout(
            distance: distance,
            calories: Double(calories),
            startDate: startDate ?? Date(),
            endDate: Date()
        )

        connectivity?.sendCommand(.stop)

        let session = buildSession()
        store?.addSession(session)

        sessionSummary = SessionSummary(
            distance: distance,
            duration: elapsedTime,
            averageSpeed: averageSpeed,
            maxSpeed: maxSpeed,
            averagePace: averagePace,
            averageHeartRate: averageHeartRate,
            averageStrokeRate: averageStrokeRate,
            calories: calories
        )

        state = .finished
    }

    func reset() {
        state = .idle
    }

    private func tick() {
        guard let startDate, state == .active else { return }
        elapsedTime = Date().timeIntervalSince(startDate) - totalPausedDuration

        if elapsedTime > 0 {
            averageSpeed = (distance / 1000.0) / (elapsedTime / 3600.0)
            if distance > 0 {
                averagePace = (elapsedTime / (distance / 500.0))
            }
        }

        if elapsedTime - lastSampleTime >= sampleInterval {
            recordSamples()
            lastSampleTime = elapsedTime
        }

        connectivity?.sendMetrics(WorkoutMetrics(
            elapsed: elapsedTime,
            distance: distance,
            speed: speed,
            pace500m: pace500m,
            heartRate: heartRate,
            strokeRate: strokeRate,
            calories: calories
        ))
    }

    private func handleLocation(_ location: CLLocation) {
        guard state == .active else { return }

        let point = LocationPoint(from: location)

        guard location.horizontalAccuracy >= 0, location.horizontalAccuracy < 50 else { return }

        if let prev = previousLocation {
            let delta = location.distance(from: prev)
            if delta > 1 && delta < 100 {
                distance += delta
            }

            let altDelta = location.altitude - prev.altitude
            if altDelta > 0 { elevationGain += altDelta }
        }

        DispatchQueue.main.async { [self] in
            self.speed = max(0, location.speed * 3.6)
            if self.speed > self.maxSpeed { self.maxSpeed = self.speed }

            if self.speed > 0.5 {
                self.pace500m = 500.0 / (location.speed)
            }

            self.altitude = location.altitude
            self.locationPoints.append(point)
        }

        previousLocation = location
    }

    private func recordSamples() {
        let t = elapsedTime
        speedSamples.append(TimeSample(elapsed: t, value: speed))
        if heartRate > 0 {
            heartRateSamples.append(TimeSample(elapsed: t, value: Double(heartRate)))
        }
        if strokeRate > 0 {
            strokeRateSamples.append(TimeSample(elapsed: t, value: Double(strokeRate)))
        }
        if pace500m > 0 && pace500m < 600 {
            paceSamples.append(TimeSample(elapsed: t, value: pace500m))
        }
        altitudeSamples.append(TimeSample(elapsed: t, value: altitude))
    }

    private func buildSession() -> WorkoutSession {
        var session = WorkoutSession(startDate: startDate ?? Date())
        session.endDate = Date()
        session.duration = elapsedTime
        session.distance = distance
        session.maxSpeed = maxSpeed
        session.maxHeartRate = Double(maxHeartRate)
        session.calories = Double(calories)
        session.elevationGain = elevationGain
        session.locationPoints = locationPoints
        session.speedSamples = speedSamples
        session.heartRateSamples = heartRateSamples
        session.strokeRateSamples = strokeRateSamples
        session.paceSamples = paceSamples
        session.altitudeSamples = altitudeSamples
        for s in heartRateSamples {
            session.addHeartRate(s.value)
        }
        for s in strokeRateSamples {
            session.addStrokeRate(s.value)
        }
        return session
    }
}

struct SessionSummary {
    let distance: Double
    let duration: TimeInterval
    let averageSpeed: Double
    let maxSpeed: Double
    let averagePace: TimeInterval
    let averageHeartRate: Int
    let averageStrokeRate: Int
    let calories: Int
}
