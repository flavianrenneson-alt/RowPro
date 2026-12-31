import Foundation
import WatchConnectivity
import Combine

struct WatchData {
    var heartRate: Double = 0
    var strokeRate: Double = 0
    var strokeCount: Int = 0
    var calories: Double = 0
    var isWorkoutActive: Bool = false
    var timestamp: Date = Date()
}

enum WatchCommand: String {
    case start, pause, resume, stop
}

struct WorkoutMetrics {
    let elapsed: TimeInterval
    let distance: Double
    let speed: Double
    let pace500m: TimeInterval
    let heartRate: Int
    let strokeRate: Int
    let calories: Int
}

final class WatchConnectivityService: NSObject, ObservableObject, WCSessionDelegate {

    static let shared = WatchConnectivityService()

    @Published var watchReachable = false
    @Published var latestWatchData = WatchData()
    @Published var isPaired = false
    @Published var isWatchAppInstalled = false

    @Published var heartRate: Int = 0
    @Published var strokeRate: Int = 0
    @Published var watchCalories: Int = 0

    var isWatchReachable: Bool { watchReachable }

    private var session: WCSession?

    override init() {
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        session = WCSession.default
        session?.delegate = self
        session?.activate()
    }

    func sendCommand(_ command: WatchCommand) {
        sendWorkoutCommand(command.rawValue)
    }

    func sendWorkoutCommand(_ command: String) {
        guard let session, session.isReachable else { return }
        session.sendMessage(["command": command], replyHandler: nil)
    }

    func sendMetrics(_ metrics: WorkoutMetrics) {
        let data: [String: Any] = [
            "type": "metrics",
            "elapsed": metrics.elapsed,
            "distance": metrics.distance,
            "speed": metrics.speed,
            "pace500m": metrics.pace500m,
            "heartRate": metrics.heartRate,
            "strokeRate": metrics.strokeRate,
            "calories": metrics.calories
        ]
        sendRealtimeData(data)
    }

    func sendRealtimeData(_ data: [String: Any]) {
        guard let session, session.isReachable else { return }
        session.sendMessage(data, replyHandler: nil)
    }

    func updateContext(_ context: [String: Any]) {
        guard let session else { return }
        try? session.updateApplicationContext(context)
    }

    func sendSessionData(_ sessionData: [String: Any]) {
        guard let session else { return }
        session.transferUserInfo(sessionData)
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            self.isPaired = session.isPaired
            self.isWatchAppInstalled = session.isWatchAppInstalled
            self.watchReachable = session.isReachable
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.watchReachable = session.isReachable
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async {
            self.processMessage(message)
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        DispatchQueue.main.async {
            self.processMessage(message)
        }
        replyHandler(["received": true])
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        DispatchQueue.main.async {
            self.processMessage(applicationContext)
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        DispatchQueue.main.async {
            self.processMessage(userInfo)
        }
    }

    private func processMessage(_ message: [String: Any]) {
        var data = latestWatchData

        if let hr = message["heartRate"] as? Double {
            data.heartRate = hr
            self.heartRate = Int(hr)
        }
        if let sr = message["strokeRate"] as? Double {
            data.strokeRate = sr
            self.strokeRate = Int(sr)
        }
        if let sc = message["strokeCount"] as? Int { data.strokeCount = sc }
        if let cal = message["calories"] as? Double {
            data.calories = cal
            self.watchCalories = Int(cal)
        }
        if let active = message["isWorkoutActive"] as? Bool { data.isWorkoutActive = active }
        data.timestamp = Date()

        latestWatchData = data
    }
}
