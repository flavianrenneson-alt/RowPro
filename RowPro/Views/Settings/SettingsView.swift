import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: WorkoutStore
    @EnvironmentObject var healthKit: HealthKitService
    @EnvironmentObject var connectivity: WatchConnectivityService
    @AppStorage("useMetric") private var useMetric = true
    @AppStorage("autoExportHealthKit") private var autoExportHealthKit = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Unités") {
                    Picker("Système", selection: $useMetric) {
                        Text("Métrique (km)").tag(true)
                        Text("Impérial (miles)").tag(false)
                    }
                }

                Section("HealthKit") {
                    Toggle("Synchronisation automatique", isOn: $autoExportHealthKit)

                    HStack {
                        Text("Statut")
                        Spacer()
                        Text(healthKit.isAuthorized ? "Autorisé" : "Non autorisé")
                            .foregroundStyle(healthKit.isAuthorized ? .green : .orange)
                    }

                    if !healthKit.isAuthorized {
                        Button("Autoriser HealthKit") {
                            healthKit.requestAuthorization()
                        }
                    }
                }

                Section("Apple Watch") {
                    HStack {
                        Text("Connexion")
                        Spacer()
                        HStack(spacing: 6) {
                            Circle()
                                .fill(connectivity.isWatchReachable ? .green : .red)
                                .frame(width: 8, height: 8)
                            Text(connectivity.isWatchReachable ? "Connectée" : "Déconnectée")
                                .foregroundStyle(connectivity.isWatchReachable ? .green : .red)
                        }
                    }

                    if connectivity.isPaired {
                        HStack {
                            Text("Apple Watch")
                            Spacer()
                            Text("Jumelée")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Données") {
                    HStack {
                        Text("Séances enregistrées")
                        Spacer()
                        Text("\(store.sessions.count)")
                            .foregroundStyle(.secondary)
                    }

                    Button("Exporter toutes les séances (CSV)") {
                        exportAll()
                    }
                }

                Section("À propos") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Build")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Réglages")
        }
    }

    private func exportAll() {
        guard let url = ExportService.exportAll(sessions: store.sessions, format: .csv) else { return }
        let activityVC = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            rootVC.present(activityVC, animated: true)
        }
    }
}
