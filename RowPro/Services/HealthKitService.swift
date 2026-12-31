import Foundation
import HealthKit
import Combine

final class HealthKitService: ObservableObject {

    @Published var isAuthorized = false
    @Published var latestHeartRate: Double = 0

    private let store = HKHealthStore()
    private var heartRateQuery: HKAnchoredObjectQuery?

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private let typesToShare: Set<HKSampleType> = [
        HKQuantityType.workoutType(),
        HKQuantityType(.heartRate),
        HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.distanceWalkingRunning)
    ]

    private let typesToRead: Set<HKObjectType> = [
        HKQuantityType.workoutType(),
        HKQuantityType(.heartRate),
        HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.distanceWalkingRunning)
    ]

    func requestAuthorization() {
        guard isAvailable else { return }
        Task {
            do {
                try await store.requestAuthorization(toShare: typesToShare, read: typesToRead)
                await MainActor.run { isAuthorized = true }
            } catch {}
        }
    }

    func startWorkout() {
        startHeartRateObserver()
    }

    func endWorkout(distance: Double, calories: Double, startDate: Date, endDate: Date) {
        stopHeartRateObserver()
    }

    func startHeartRateObserver() {
        let heartRateType = HKQuantityType(.heartRate)
        let predicate = HKQuery.predicateForSamples(withStart: Date(), end: nil)

        heartRateQuery = HKAnchoredObjectQuery(
            type: heartRateType,
            predicate: predicate,
            anchor: nil,
            limit: HKObjectQueryNoLimit
        ) { [weak self] _, samples, _, _, _ in
            self?.processHeartRateSamples(samples)
        }

        heartRateQuery?.updateHandler = { [weak self] _, samples, _, _, _ in
            self?.processHeartRateSamples(samples)
        }

        if let query = heartRateQuery {
            store.execute(query)
        }
    }

    func stopHeartRateObserver() {
        if let query = heartRateQuery {
            store.stop(query)
            heartRateQuery = nil
        }
    }

    private func processHeartRateSamples(_ samples: [HKSample]?) {
        guard let quantitySamples = samples as? [HKQuantitySample],
              let latest = quantitySamples.last else { return }

        let bpm = latest.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        DispatchQueue.main.async { self.latestHeartRate = bpm }
    }

    func saveWorkout(session: WorkoutSession) {
        guard isAvailable else { return }
        Task {
            do {
                let config = HKWorkoutConfiguration()
                config.activityType = .rowing
                config.locationType = .outdoor

                let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
                try await builder.beginCollection(at: session.startDate)

                var samples: [HKQuantitySample] = []

                if session.distance > 0 {
                    let distanceQuantity = HKQuantity(unit: .meter(), doubleValue: session.distance)
                    let distanceSample = HKQuantitySample(
                        type: HKQuantityType(.distanceWalkingRunning),
                        quantity: distanceQuantity,
                        start: session.startDate,
                        end: session.endDate ?? Date()
                    )
                    samples.append(distanceSample)
                }

                if session.calories > 0 {
                    let calorieQuantity = HKQuantity(unit: .kilocalorie(), doubleValue: session.calories)
                    let calorieSample = HKQuantitySample(
                        type: HKQuantityType(.activeEnergyBurned),
                        quantity: calorieQuantity,
                        start: session.startDate,
                        end: session.endDate ?? Date()
                    )
                    samples.append(calorieSample)
                }

                for hrPoint in session.heartRatePoints {
                    let hrQuantity = HKQuantity(unit: HKUnit.count().unitDivided(by: .minute()), doubleValue: hrPoint.bpm)
                    let hrSample = HKQuantitySample(
                        type: HKQuantityType(.heartRate),
                        quantity: hrQuantity,
                        start: hrPoint.timestamp,
                        end: hrPoint.timestamp
                    )
                    samples.append(hrSample)
                }

                if !samples.isEmpty {
                    try await builder.addSamples(samples)
                }

                try await builder.endCollection(at: session.endDate ?? Date())
                try await builder.finishWorkout()
            } catch {}
        }
    }
}
