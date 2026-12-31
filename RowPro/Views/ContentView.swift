import SwiftUI

struct ContentView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "chart.bar.fill")
                }
                .tag(0)

            WorkoutView()
                .tabItem {
                    Label("Entraînement", systemImage: "figure.rowing")
                }
                .tag(1)

            RaceModeView()
                .tabItem {
                    Label("Course", systemImage: "flag.checkered")
                }
                .tag(2)

            HistoryListView()
                .tabItem {
                    Label("Historique", systemImage: "clock.arrow.circlepath")
                }
                .tag(3)

            SettingsView()
                .tabItem {
                    Label("Réglages", systemImage: "gearshape.fill")
                }
                .tag(4)
        }
        .tint(.blue)
    }
}
