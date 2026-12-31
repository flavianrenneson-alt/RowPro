import Foundation
import CoreMotion
import Combine

enum StrokeDetectorState {
    case idle
    case calibrating
    case candidateStroke
    case rowing
    case paused
}

final class StrokeDetector: ObservableObject {

    @Published var strokeRate: Double = 0
    @Published var strokeCount: Int = 0
    @Published var isDetecting = false
    @Published var state: StrokeDetectorState = .idle

    var onStrokeRateUpdate: ((Int) -> Void)?

    private let motionManager = CMMotionManager()
    private let queue = OperationQueue()

    private var lowPassFilter = BiquadFilter()
    private var sampleBuffer: [Double] = []
    private var peakTimestamps: [TimeInterval] = []
    private var intervalHistory: [Double] = []
    private var calibrationSamples: [Double] = []

    private let sampleRate: Double = 50.0
    private let minInterval: Double = 0.8
    private let maxInterval: Double = 4.5
    private let calibrationDuration: Double = 5.0
    private let maxIntervalHistory = 5
    private let outlierThresholdFraction = 0.30

    private var calibrationStart: TimeInterval = 0
    private var lastPeakTime: TimeInterval = 0
    private var adaptiveThreshold: Double = 0.5
    private var isInRefractory = false

    init() {
        queue.name = "com.rowpro.strokedetector"
        queue.maxConcurrentOperationCount = 1
        configureLowPassFilter(cutoff: 3.0, sampleRate: sampleRate)
    }

    func start() {
        guard motionManager.isDeviceMotionAvailable else { return }

        reset()
        state = .calibrating
        isDetecting = true
        calibrationStart = ProcessInfo.processInfo.systemUptime

        motionManager.deviceMotionUpdateInterval = 1.0 / sampleRate
        motionManager.startDeviceMotionUpdates(using: .xArbitraryCorrectedZVertical, to: queue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.processSample(motion)
        }
    }

    func stop() {
        motionManager.stopDeviceMotionUpdates()
        isDetecting = false
        state = .idle
    }

    func pause() {
        state = .paused
    }

    func resume() {
        state = intervalHistory.count >= 2 ? .rowing : .candidateStroke
        lastPeakTime = ProcessInfo.processInfo.systemUptime
    }

    private func reset() {
        strokeRate = 0
        strokeCount = 0
        sampleBuffer.removeAll()
        peakTimestamps.removeAll()
        intervalHistory.removeAll()
        calibrationSamples.removeAll()
        lowPassFilter.reset()
        lastPeakTime = 0
        adaptiveThreshold = 0.5
        isInRefractory = false
    }

    private func processSample(_ motion: CMDeviceMotion) {
        let rate = motion.rotationRate
        let magnitude = sqrt(rate.x * rate.x + rate.y * rate.y + rate.z * rate.z)
        let filtered = lowPassFilter.process(magnitude)
        let now = motion.timestamp

        switch state {
        case .calibrating:
            calibrationSamples.append(filtered)
            if now - calibrationStart >= calibrationDuration {
                finalizeCalibration()
            }

        case .candidateStroke, .rowing:
            detectPeak(value: filtered, timestamp: now)

        case .idle, .paused:
            break
        }
    }

    private func finalizeCalibration() {
        guard !calibrationSamples.isEmpty else {
            state = .candidateStroke
            return
        }

        let sorted = calibrationSamples.sorted()
        let median = sorted[sorted.count / 2]
        let mad = medianAbsoluteDeviation(sorted, median: median)
        adaptiveThreshold = median + 2.5 * max(mad, 0.1)

        calibrationSamples.removeAll()
        state = .candidateStroke
    }

    private func detectPeak(value: Double, timestamp: TimeInterval) {
        sampleBuffer.append(value)
        if sampleBuffer.count > 10 { sampleBuffer.removeFirst() }

        guard sampleBuffer.count >= 5 else { return }

        let idx = sampleBuffer.count - 3
        let candidate = sampleBuffer[idx]

        let isPeak = candidate > sampleBuffer[idx - 1] &&
                     candidate > sampleBuffer[idx - 2] &&
                     candidate > sampleBuffer[idx + 1] &&
                     candidate > sampleBuffer[idx + 2] &&
                     candidate > adaptiveThreshold

        guard isPeak else { return }

        let peakTime = timestamp - (2.0 / sampleRate)

        if lastPeakTime > 0 {
            let interval = peakTime - lastPeakTime

            guard interval >= minInterval, interval <= maxInterval else {
                if interval < minInterval { return }
                lastPeakTime = peakTime
                return
            }

            if !intervalHistory.isEmpty {
                let recentMedian = medianValue(intervalHistory)
                let deviation = abs(interval - recentMedian) / recentMedian
                if deviation > outlierThresholdFraction && intervalHistory.count >= 3 {
                    lastPeakTime = peakTime
                    return
                }
            }

            intervalHistory.append(interval)
            if intervalHistory.count > maxIntervalHistory {
                intervalHistory.removeFirst()
            }

            updateThreshold(latestPeak: candidate)

            DispatchQueue.main.async {
                self.strokeCount += 1
                self.strokeRate = self.computeSPM()
                self.onStrokeRateUpdate?(Int(self.strokeRate))
                if self.state == .candidateStroke && self.intervalHistory.count >= 2 {
                    self.state = .rowing
                }
            }
        }

        lastPeakTime = peakTime
        peakTimestamps.append(peakTime)
        if peakTimestamps.count > 20 { peakTimestamps.removeFirst() }
    }

    private func computeSPM() -> Double {
        guard !intervalHistory.isEmpty else { return 0 }
        let medInterval = medianValue(intervalHistory)
        return 60.0 / medInterval
    }

    private func updateThreshold(latestPeak: Double) {
        let recentPeaks = sampleBuffer.filter { $0 > adaptiveThreshold * 0.5 }
        guard !recentPeaks.isEmpty else { return }
        let sorted = recentPeaks.sorted()
        let median = sorted[sorted.count / 2]
        let mad = medianAbsoluteDeviation(sorted, median: median)
        adaptiveThreshold = max(median * 0.4, median - 1.5 * mad)
    }

    private func medianValue(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        let n = sorted.count
        if n == 0 { return 0 }
        return n % 2 == 0 ? (sorted[n/2 - 1] + sorted[n/2]) / 2.0 : sorted[n/2]
    }

    private func medianAbsoluteDeviation(_ sorted: [Double], median: Double) -> Double {
        let deviations = sorted.map { abs($0 - median) }.sorted()
        return deviations[deviations.count / 2]
    }

    private func configureLowPassFilter(cutoff: Double, sampleRate: Double) {
        let omega = 2.0 * Double.pi * cutoff / sampleRate
        let sinOmega = sin(omega)
        let cosOmega = cos(omega)
        let alpha = sinOmega / (2.0 * sqrt(2.0))

        let b0 = (1.0 - cosOmega) / 2.0
        let b1 = 1.0 - cosOmega
        let b2 = (1.0 - cosOmega) / 2.0
        let a0 = 1.0 + alpha
        let a1 = -2.0 * cosOmega
        let a2 = 1.0 - alpha

        lowPassFilter = BiquadFilter(
            b0: b0 / a0, b1: b1 / a0, b2: b2 / a0,
            a1: a1 / a0, a2: a2 / a0
        )
    }
}

struct BiquadFilter {
    var b0: Double
    var b1: Double
    var b2: Double
    var a1: Double
    var a2: Double

    private var x1: Double = 0, x2: Double = 0
    private var y1: Double = 0, y2: Double = 0

    init(b0: Double = 1, b1: Double = 0, b2: Double = 0, a1: Double = 0, a2: Double = 0) {
        self.b0 = b0; self.b1 = b1; self.b2 = b2; self.a1 = a1; self.a2 = a2
    }

    mutating func process(_ input: Double) -> Double {
        let output = b0 * input + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = input
        y2 = y1; y1 = output
        return output
    }

    mutating func reset() {
        x1 = 0; x2 = 0; y1 = 0; y2 = 0
    }
}
