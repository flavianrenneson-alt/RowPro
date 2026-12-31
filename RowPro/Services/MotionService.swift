import Foundation
import CoreMotion
import Combine

final class MotionService: ObservableObject {

    @Published var acceleration: CMAcceleration = CMAcceleration(x: 0, y: 0, z: 0)
    @Published var rotationRate: CMRotationRate = CMRotationRate(x: 0, y: 0, z: 0)
    @Published var gravity: CMAcceleration = CMAcceleration(x: 0, y: 0, z: 0)
    @Published var heading: Double = 0
    @Published var isAvailable = false

    private let motionManager = CMMotionManager()
    private let queue = OperationQueue()

    init() {
        queue.name = "com.rowpro.motion"
        queue.maxConcurrentOperationCount = 1
        isAvailable = motionManager.isDeviceMotionAvailable
    }

    func start(interval: TimeInterval = 1.0 / 50.0) {
        guard motionManager.isDeviceMotionAvailable else { return }

        motionManager.deviceMotionUpdateInterval = interval
        motionManager.startDeviceMotionUpdates(using: .xArbitraryCorrectedZVertical, to: queue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            DispatchQueue.main.async {
                self.acceleration = motion.userAcceleration
                self.rotationRate = motion.rotationRate
                self.gravity = motion.gravity
                self.heading = motion.heading
            }
        }
    }

    func stop() {
        motionManager.stopDeviceMotionUpdates()
    }

    func startRawAccelerometer(interval: TimeInterval = 1.0 / 50.0, handler: @escaping (CMAccelerometerData) -> Void) {
        guard motionManager.isAccelerometerAvailable else { return }
        motionManager.accelerometerUpdateInterval = interval
        motionManager.startAccelerometerUpdates(to: queue) { data, _ in
            guard let data else { return }
            handler(data)
        }
    }

    func stopRawAccelerometer() {
        motionManager.stopAccelerometerUpdates()
    }
}
