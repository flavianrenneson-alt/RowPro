import Foundation
import CoreMotion

final class WatchStrokeDetector: ObservableObject {
    @Published var strokeRate: Int = 0
    @Published var strokeCount: Int = 0

    private let motionManager = CMMotionManager()
    private var intervalBuffer: [TimeInterval] = []
    private var magnitudeBuffer: [Double] = []
    private var lastPeakTime: TimeInterval = 0
    private var startTime: TimeInterval = 0
    private var sampleCount: Int = 0
    private var state: StrokeState = .idle

    // Butterworth low-pass filter state
    private var x1: Double = 0, x2: Double = 0
    private var y1: Double = 0, y2: Double = 0

    // Butterworth coefficients for 3Hz cutoff at 50Hz sample rate
    // 2nd order low-pass: prewarped bilinear transform
    private let b0: Double = 0.0674552738890719
    private let b1: Double = 0.1349105477781438
    private let b2: Double = 0.0674552738890719
    private let a1: Double = -1.1429805025399011
    private let a2: Double = 0.4128015980961886

    private let minInterval: TimeInterval = 0.8    // ~75 SPM max
    private let maxInterval: TimeInterval = 4.5    // ~13 SPM min
    private let bufferSize = 5
    private let magnitudeWindowSize = 50           // 1 second at 50Hz

    enum StrokeState {
        case idle
        case rowing
        case paused
    }

    var isRunning: Bool {
        motionManager.isDeviceMotionActive
    }

    func start() {
        guard motionManager.isDeviceMotionAvailable else { return }

        resetFilterState()
        strokeRate = 0
        strokeCount = 0
        intervalBuffer.removeAll()
        magnitudeBuffer.removeAll()
        lastPeakTime = 0
        sampleCount = 0
        state = .idle
        startTime = ProcessInfo.processInfo.systemUptime

        motionManager.deviceMotionUpdateInterval = 1.0 / 50.0 // 50Hz
        motionManager.startDeviceMotionUpdates(
            using: .xArbitraryCorrectedZVertical,
            to: OperationQueue()
        ) { [weak self] motion, _ in
            guard let self = self, let motion = motion else { return }
            self.processMotion(motion)
        }
    }

    func stop() {
        motionManager.stopDeviceMotionUpdates()
        state = .paused
    }

    func pause() {
        motionManager.stopDeviceMotionUpdates()
        state = .paused
    }

    func resume() {
        start()
        state = .rowing
    }

    // MARK: - Motion Processing

    private func processMotion(_ motion: CMDeviceMotion) {
        let rate = motion.rotationRate
        let magnitude = sqrt(rate.x * rate.x + rate.y * rate.y + rate.z * rate.z)
        let filtered = applyLowPass(magnitude)
        let now = motion.timestamp

        sampleCount += 1

        // Reduce to 25Hz after 30 min to save battery
        if sampleCount > 90000 && sampleCount % 2 != 0 {
            return
        }

        magnitudeBuffer.append(filtered)
        if magnitudeBuffer.count > magnitudeWindowSize {
            magnitudeBuffer.removeFirst()
        }

        guard magnitudeBuffer.count >= 20 else { return }

        let threshold = adaptiveThreshold()
        let timeSinceLastPeak = lastPeakTime > 0 ? now - lastPeakTime : Double.greatestFiniteMagnitude

        if filtered > threshold && timeSinceLastPeak >= minInterval {
            if isPeak(filtered) {
                if lastPeakTime > 0 && timeSinceLastPeak <= maxInterval {
                    intervalBuffer.append(timeSinceLastPeak)
                    if intervalBuffer.count > bufferSize {
                        intervalBuffer.removeFirst()
                    }

                    if state == .idle && intervalBuffer.count >= 3 {
                        state = .rowing
                    }
                }

                lastPeakTime = now

                if state == .rowing {
                    DispatchQueue.main.async {
                        self.strokeCount += 1
                        self.strokeRate = self.computeSPM()
                    }
                }
            }
        }

        // Decay: if no stroke for >5s, reset to idle
        if timeSinceLastPeak > 5.0 && state == .rowing {
            state = .idle
            DispatchQueue.main.async {
                self.strokeRate = 0
            }
        }
    }

    // MARK: - Butterworth Low-Pass Filter

    private func applyLowPass(_ x0: Double) -> Double {
        let y0 = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = x0
        y2 = y1; y1 = y0
        return y0
    }

    private func resetFilterState() {
        x1 = 0; x2 = 0; y1 = 0; y2 = 0
    }

    // MARK: - Adaptive Threshold (median + 2.5 * MAD)

    private func adaptiveThreshold() -> Double {
        let sorted = magnitudeBuffer.sorted()
        let median = sorted[sorted.count / 2]
        let deviations = magnitudeBuffer.map { abs($0 - median) }.sorted()
        let mad = deviations[deviations.count / 2]
        return median + 2.5 * max(mad, 0.1)
    }

    // MARK: - Peak Detection

    private func isPeak(_ current: Double) -> Bool {
        guard magnitudeBuffer.count >= 3 else { return false }
        let n = magnitudeBuffer.count
        return magnitudeBuffer[n - 2] >= magnitudeBuffer[n - 3] &&
               magnitudeBuffer[n - 2] >= current
    }

    // MARK: - SPM Calculation (median of recent intervals)

    private func computeSPM() -> Int {
        guard !intervalBuffer.isEmpty else { return 0 }
        let sorted = intervalBuffer.sorted()
        let medianInterval = sorted[sorted.count / 2]

        // Reject outliers: >30% deviation from median
        let valid = intervalBuffer.filter { abs($0 - medianInterval) / medianInterval < 0.3 }
        guard !valid.isEmpty else { return Int(60.0 / medianInterval) }

        let avgInterval = valid.reduce(0, +) / Double(valid.count)
        return max(0, min(75, Int(60.0 / avgInterval)))
    }
}
