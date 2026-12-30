import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

/// Manages iOS Live Activities for active severe weather warnings or storm monitoring.
@MainActor
public final class LiveActivityManager {
    public static let shared = LiveActivityManager()

    private init() {}

    public var isSupported: Bool {
        #if canImport(ActivityKit) && os(iOS)
        return ActivityAuthorizationInfo().areActivitiesEnabled
        #else
        return false
        #endif
    }

    public func startOrUpdate(alert: WeatherAlert, locationName: String, temperatureText: String, windText: String) async {
        #if canImport(ActivityKit) && os(iOS)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = StormScopeActivityAttributes.ContentState(
            headline: alert.headline ?? alert.event,
            eventType: alert.event,
            severityRaw: alert.severity.rawValue,
            temperatureText: temperatureText,
            windText: windText,
            areaSummary: alert.areaDesc,
            expiresAt: alert.ends ?? alert.expires,
            updatedAt: Date()
        )
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(900))

        if let existing = Activity<StormScopeActivityAttributes>.activities.first {
            await existing.update(content)
        } else {
            let attributes = StormScopeActivityAttributes(locationName: locationName, officeCode: alert.senderName)
            _ = try? Activity<StormScopeActivityAttributes>.request(attributes: attributes, content: content, pushType: nil)
        }
        #endif
    }

    public func endAll() async {
        #if canImport(ActivityKit) && os(iOS)
        for activity in Activity<StormScopeActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        #endif
    }
}
