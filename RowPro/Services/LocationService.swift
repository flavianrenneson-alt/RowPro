import Foundation
import CoreLocation
import Combine

final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {

    @Published var currentLocation: CLLocation?
    @Published var totalDistance: Double = 0
    @Published var currentSpeed: Double = 0
    @Published var currentAltitude: Double = 0
    @Published var elevationGain: Double = 0
    @Published var maxSpeed: Double = 0
    @Published var isTracking = false

    var onLocationUpdate: ((CLLocation) -> Void)?

    private(set) var locations: [CLLocation] = []

    private let manager = CLLocationManager()
    private var previousLocation: CLLocation?
    private var previousAltitude: Double?
    private var isPaused = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = 2
        manager.activityType = .otherNavigation
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
    }

    func requestAuthorization() {
        manager.requestWhenInUseAuthorization()
    }

    func start() {
        locations.removeAll()
        totalDistance = 0
        currentSpeed = 0
        currentAltitude = 0
        elevationGain = 0
        maxSpeed = 0
        previousLocation = nil
        previousAltitude = nil
        isPaused = false
        isTracking = true
        manager.startUpdatingLocation()
    }

    func stop() {
        manager.stopUpdatingLocation()
        isTracking = false
        isPaused = false
    }

    func pause() {
        isPaused = true
    }

    func resume() {
        isPaused = false
        previousLocation = locations.last
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations newLocations: [CLLocation]) {
        guard !isPaused else { return }

        for location in newLocations {
            guard location.horizontalAccuracy >= 0,
                  location.horizontalAccuracy <= 20 else { continue }

            currentLocation = location
            locations.append(location)

            let speed = max(location.speed, 0)
            currentSpeed = speed
            if speed > maxSpeed { maxSpeed = speed }

            currentAltitude = location.altitude

            if let prev = previousLocation {
                let delta = location.distance(from: prev)
                if delta < 100 {
                    totalDistance += delta
                }
            }

            if let prevAlt = previousAltitude {
                let altDelta = location.altitude - prevAlt
                if altDelta > 0 {
                    elevationGain += altDelta
                }
            }

            previousLocation = location
            previousAltitude = location.altitude

            onLocationUpdate?(location)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse ||
           manager.authorizationStatus == .authorizedAlways {
            if isTracking {
                manager.startUpdatingLocation()
            }
        }
    }
}
