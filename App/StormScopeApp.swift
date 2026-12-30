import SwiftUI
import UIKit
import SwiftData
import BackgroundTasks

@main
struct StormScopeApp: App {
    @State private var appState = AppState()
    let modelContainer: ModelContainer

    init() {
        let schema = Schema([
            SavedLocationRecord.self,
            FieldObservationRecord.self,
            StoredWeatherSnapshotRecord.self,
            AlertHistoryRecord.self,
            CachedPayloadRecord.self,
            ArticleBookmarkRecord.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            modelContainer = try ModelContainer(for: schema, configurations: [config])
        } catch {
            // Safe fallback to in-memory store if schema migration ever fails on a test device
            let memConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            modelContainer = try! ModelContainer(for: schema, configurations: [memConfig])
        }

        // Seed Southeast Michigan defaults on first launch
        let ctx = modelContainer.mainContext
        let count = (try? ctx.fetchCount(FetchDescriptor<SavedLocationRecord>())) ?? 0
        if count == 0 {
            for loc in SoutheastMichiganPresets.communities {
                ctx.insert(SavedLocationRecord(from: loc))
            }
            try? ctx.save()
        }

        // Register BGAppRefreshTask
        BGTaskScheduler.shared.register(forTaskWithIdentifier: AlertNotificationManager.refreshTaskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else { return }
            Self.handleBackgroundRefresh(task: refreshTask)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(appState: appState)
                .preferredColorScheme(appState.colorTheme.colorScheme)
                .onOpenURL { url in
                    appState.handleDeepLink(url)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                    AlertNotificationManager.shared.scheduleBackgroundRefresh()
                }
        }
        .modelContainer(modelContainer)
    }

    private static func handleBackgroundRefresh(task: BGAppRefreshTask) {
        let work = Task {
            let saved = UserDefaults.standard.data(forKey: "pref.selectedLocation")
                .flatMap { try? JSONDecoder().decode(WeatherLocation.self, from: $0) }
                ?? SoutheastMichiganPresets.communities.first!

            do {
                let bundle = try await WeatherRepository.shared.loadWeatherBundle(for: saved, forceRefresh: true)
                let alerts = (try? await WeatherRepository.shared.loadAlerts(area: saved.stateCode, forceRefresh: true).alerts) ?? []
                let today = bundle.daily.first
                let snapshot = WidgetWeatherSnapshot(
                    locationName: saved.name,
                    stateCode: saved.stateCode,
                    temperatureC: bundle.current.temperatureC,
                    feelsLikeC: bundle.current.feelsLikeC,
                    highC: today?.tempMaxC,
                    lowC: today?.tempMinC,
                    condition: bundle.current.condition,
                    conditionText: bundle.current.conditionText,
                    humidityPercent: bundle.current.humidityPercent,
                    windSpeedMs: bundle.current.windSpeedMs,
                    windDirectionDeg: bundle.current.windDirectionDeg,
                    pressureHPa: bundle.current.pressureHPa,
                    precipitationProbabilityPercent: bundle.current.precipitationProbabilityPercent,
                    isDaytime: bundle.current.isDaytime,
                    activeAlertCount: alerts.count,
                    topAlertEvent: alerts.first?.event,
                    topAlertSeverity: alerts.first?.severity,
                    topAlertExpires: alerts.first?.ends ?? alerts.first?.expires,
                    preferredUnitSystem: UnitSystem(rawValue: UserDefaults.standard.string(forKey: "pref.unitSystem") ?? "") ?? .imperial,
                    origin: bundle.freshness.origin,
                    sourceName: bundle.freshness.sourceName,
                    updatedAt: Date()
                )
                WidgetSnapshotStore.save(snapshot)
                task.setTaskCompleted(success: true)
            } catch {
                task.setTaskCompleted(success: false)
            }
        }

        task.expirationHandler = {
            work.cancel()
        }
        AlertNotificationManager.shared.scheduleBackgroundRefresh()
    }
}
