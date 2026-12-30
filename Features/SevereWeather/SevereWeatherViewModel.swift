import Foundation
import SwiftData
import Observation

public enum AlertScope: String, CaseIterable, Identifiable, Sendable {
    case monitored = "Monitored"
    case state = "State"
    case national = "US Active"

    public var id: String { rawValue }
}

@MainActor
@Observable
public final class SevereWeatherViewModel {
    public var scope: AlertScope = .state
    public var selectedCategory: AlertCategory? = nil
    public var searchText: String = ""
    public var alerts: [WeatherAlert] = []
    public var freshness: FreshnessMetadata?
    public var isLoading: Bool = false
    public var error: StormScopeError?
    public var showExpiredHistory: Bool = false

    private let repository: WeatherRepository

    public init(repository: WeatherRepository = .shared) {
        self.repository = repository
    }

    public func load(
        location: WeatherLocation,
        monitoredCounties: Set<String>,
        minimumNotificationSeverity: AlertSeverity,
        warningsOnlyNotifications: Bool,
        notificationsEnabled: Bool,
        modelContext: ModelContext?,
        forceRefresh: Bool = false
    ) async {
        isLoading = alerts.isEmpty || forceRefresh
        error = nil
        do {
            let area: String?
            switch scope {
            case .monitored, .state:
                area = location.stateCode.count == 2 ? location.stateCode : "MI"
            case .national:
                area = nil
            }
            let result = try await repository.loadAlerts(area: area, point: nil, forceRefresh: forceRefresh)
            self.alerts = result.alerts
            self.freshness = result.freshness

            // Persist history in SwiftData for offline review & recently expired tracking
            if let ctx = modelContext {
                for alert in result.alerts.prefix(80) {
                    let record = AlertHistoryRecord(from: alert)
                    ctx.insert(record)
                }
                try? ctx.save()
            }

            // Trigger local notifications strictly from real official NWS alert data
            if notificationsEnabled {
                await AlertNotificationManager.shared.notifyNewOfficialAlerts(
                    result.alerts,
                    monitoredUGCs: monitoredCounties,
                    minimumSeverity: minimumNotificationSeverity,
                    warningsOnly: warningsOnlyNotifications
                )
            }
        } catch let err as StormScopeError {
            self.error = err
        } catch {
            self.error = .unknown(source: "NWS Alerts", detail: error.localizedDescription)
        }
        isLoading = false
    }

    public func filteredAlerts(monitoredCounties: Set<String>) -> [WeatherAlert] {
        alerts.filter { alert in
            if scope == .monitored && !monitoredCounties.isEmpty {
                let ugcMatch = !Set(alert.ugcCodes).isDisjoint(with: monitoredCounties)
                let areaMatch = monitoredCounties.contains { code in
                    if let preset = SoutheastMichiganPresets.counties.first(where: { $0.id == code }) {
                        return alert.areaDesc.localizedCaseInsensitiveContains(preset.name.replacingOccurrences(of: " County", with: ""))
                    }
                    return false
                }
                if !ugcMatch && !areaMatch { return false }
            }
            if let cat = selectedCategory, alert.category != cat { return false }
            if !searchText.isEmpty {
                let q = searchText.lowercased()
                return alert.event.lowercased().contains(q)
                    || alert.areaDesc.lowercased().contains(q)
                    || alert.senderName.lowercased().contains(q)
            }
            return true
        }
    }
}
