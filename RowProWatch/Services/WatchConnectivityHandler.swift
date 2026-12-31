import Foundation
import WatchConnectivity

final class WatchConnectivityHandler: NSObject, ObservableObject, WCSessionDelegate {
    private var session: WCSession?
    private var syncTimer: Timer?

    @Published var isReachable: Bool = false

    override init() {
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        session = WCSession.default
        session?.delegate = self
        session?.activate()
    }

    // MARK: - Send Real-Time Data

    func sendRealtimeUpdate(
        heartRate: Int,
        distance: Double,
        speed: Double,
        pace: TimeInterval,
        strokeRate: Int,
        strokeCount: Int,
        calories: Int,
        elapsedTime: TimeInterval,
        latitude: Double?,
        longitude: Double?
    ) {
        guard let session = session, session.isReachable else { return }

        var message: [String: Any] = [
            "type": "realtimeUpdate",
            "heartRate": heartRate,
            "distance": distance,
            "speed": speed,
            "pace": pace,
            "strokeRate": strokeRate,
            "strokeCount": strokeCount,
            "calories": calories,
            "elapsedTime": elapsedTime,
            "timestamp": Date().timeIntervalSince1970
        ]

        if let lat = latitude, let lon = longitude {
            message["latitude"] = lat
            message["longitude"] = lon
        }

        session.sendMessage(message, replyHandler: nil) { error in
            print("WC send error: \(error.localizedDescription)")
        }
    }

    // MARK: - Send Session Summary

    func sendSessionSummary(_ summary: [String: Any]) {
        guard let session = session else { return }
        session.transferUserInfo(summary)
    }

    // MARK: - Send Workout State Changes

    func sendWorkoutStateChange(state: String) {
        guard let session = session, session.isReachable else { return }
        session.sendMessage(
            ["type": "stateChange", "state": state],
            replyHandler: nil,
            errorHandler: nil
        )
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let type = message["type"] as? String else { return }
        switch type {
        case "command":
            if let command = message["command"] as? String {
                handleCommand(command)
            }
        default:
            break
        }
    }

    private func handleCommand(_ command: String) {
        NotificationCenter.default.post(
            name: .watchReceivedCommand,
            object: nil,
            userInfo: ["command": command]
        )
    }
}

extension Notification.Name {
    static let watchReceivedCommand = Notification.Name("watchReceivedCommand")
}
