import SwiftUI

@main
struct RowProApp: App {
    @StateObject private var workoutStore = WorkoutStore()
    @StateObject private var healthKitService = HealthKitService()
    @StateObject private var connectivityService = WatchConnectivityService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(workoutStore)
                .environmentObject(healthKitService)
                .environmentObject(connectivityService)
                .onAppear {
                    healthKitService.requestAuthorization()
                    connectivityService.activate()
                }
        }
    }
}
