import Foundation
import UserNotifications
import BackgroundTasks

/// Manages local UNUserNotificationCenter alerts derived strictly from official NWS CAP alerts,
/// plus BGAppRefreshTask scheduling for periodic alert/widget updates.
@MainActor
public final class AlertNotificationManager: NSObject, UNUserNotificationCenterDelegate {
    public static let shared = AlertNotificationManager()
    public static let refreshTaskIdentifier = "com.stormscope.app.refresh"

    private let center = UNUserNotificationCenter.current()
    private let notifiedIDsKey = "stormscope.notified.alert.ids"
    public private(set) var isAuthorized: Bool = false

    public override init() {
        super.init()
        center.delegate = self
    }

    public func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            isAuthorized = granted
            return granted
        } catch {
            isAuthorized = false
            return false
        }
    }

    public func refreshAuthorizationStatus() async {
        let settings = await center.notificationSettings()
        isAuthorized = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    /// Schedules local notifications for newly discovered official NWS alerts matching user filters.
    public func notifyNewOfficialAlerts(
        _ alerts: [WeatherAlert],
        monitoredUGCs: Set<String>,
        minimumSeverity: AlertSeverity,
        warningsOnly: Bool
    ) async {
        await refreshAuthorizationStatus()
        guard isAuthorized else { return }

        var seen = Set(UserDefaults.standard.stringArray(forKey: notifiedIDsKey) ?? [])
        for alert in alerts {
            guard !seen.contains(alert.id), !alert.isExpired else { continue }
            guard alert.severity >= minimumSeverity else { continue }
            if warningsOnly && !alert.isWarning { continue }
            if !monitoredUGCs.isEmpty {
                let matchesUGC = !Set(alert.ugcCodes).isDisjoint(with: monitoredUGCs)
                let matchesArea = monitoredUGCs.contains { code in
                    if let preset = SoutheastMichiganPresets.counties.first(where: { $0.id == code }) {
                        return alert.areaDesc.localizedCaseInsensitiveContains(preset.name.replacingOccurrences(of: " County", with: ""))
                    }
                    return false
                }
                if !matchesUGC && !matchesArea { continue }
            }

            let content = UNMutableNotificationContent()
            content.title = "Official NWS \(alert.event)"
            content.subtitle = "\(alert.severity.rawValue) · \(alert.senderName)"
            content.body = "\(alert.areaDesc). \(alert.instruction ?? alert.headline ?? "")"
            content.sound = .default
            content.userInfo = ["hub": "severeWeather", "alertID": alert.id]

            let req = UNNotificationRequest(identifier: alert.id, content: content, trigger: nil)
            try? await center.add(req)
            seen.insert(alert.id)
        }
        // Keep last 150 notified IDs
        UserDefaults.standard.set(Array(seen.suffix(150)), forKey: notifiedIDsKey)
    }

    public func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
