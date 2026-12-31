import SwiftUI
import HealthKit

@main
struct RowProWatchApp: App {
    @StateObject private var workoutManager = WatchWorkoutManager()
    @StateObject private var connectivityHandler = WatchConnectivityHandler()

    var body: some Scene {
        WindowGroup {
            NavigationView {
                WatchStartView()
            }
            .environmentObject(workoutManager)
            .environmentObject(connectivityHandler)
            .onAppear {
                workoutManager.requestAuthorization()
                connectivityHandler.activate()
            }
        }
    }
}
