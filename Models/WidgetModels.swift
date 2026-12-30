import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

public enum StormScopeSharedConstants {
    public static let appGroupID = "group.com.stormscope.app"
    public static let widgetSnapshotKey = "stormscope.widget.snapshot.v1"
    public static let widgetSnapshotFilename = "widget_snapshot.json"
}

/// Compact weather + alert snapshot serialized from the main app to WidgetKit widgets.
public struct WidgetWeatherSnapshot: Codable, Hashable, Sendable {
    public let locationName: String
    public let stateCode: String
    public let temperatureC: Double?
    public let feelsLikeC: Double?
    public let highC: Double?
    public let lowC: Double?
    public let condition: WeatherConditionCode
    public let conditionText: String
    public let humidityPercent: Double?
    public let windSpeedMs: Double?
    public let windDirectionDeg: Double?
    public let pressureHPa: Double?
    public let precipitationProbabilityPercent: Double?
    public let isDaytime: Bool
    public let activeAlertCount: Int
    public let topAlertEvent: String?
    public let topAlertSeverity: AlertSeverity?
    public let topAlertExpires: Date?
    public let preferredUnitSystem: UnitSystem
    public let origin: DataSourceOrigin
    public let sourceName: String
    public let updatedAt: Date

    public init(
        locationName: String,
        stateCode: String,
        temperatureC: Double?,
        feelsLikeC: Double?,
        highC: Double?,
        lowC: Double?,
        condition: WeatherConditionCode,
        conditionText: String,
        humidityPercent: Double?,
        windSpeedMs: Double?,
        windDirectionDeg: Double?,
        pressureHPa: Double?,
        precipitationProbabilityPercent: Double?,
        isDaytime: Bool,
        activeAlertCount: Int,
        topAlertEvent: String?,
        topAlertSeverity: AlertSeverity?,
        topAlertExpires: Date?,
        preferredUnitSystem: UnitSystem,
        origin: DataSourceOrigin,
        sourceName: String,
        updatedAt: Date = Date()
    ) {
        self.locationName = locationName
        self.stateCode = stateCode
        self.temperatureC = temperatureC
        self.feelsLikeC = feelsLikeC
        self.highC = highC
        self.lowC = lowC
        self.condition = condition
        self.conditionText = conditionText
        self.humidityPercent = humidityPercent
        self.windSpeedMs = windSpeedMs
        self.windDirectionDeg = windDirectionDeg
        self.pressureHPa = pressureHPa
        self.precipitationProbabilityPercent = precipitationProbabilityPercent
        self.isDaytime = isDaytime
        self.activeAlertCount = activeAlertCount
        self.topAlertEvent = topAlertEvent
        self.topAlertSeverity = topAlertSeverity
        self.topAlertExpires = topAlertExpires
        self.preferredUnitSystem = preferredUnitSystem
        self.origin = origin
        self.sourceName = sourceName
        self.updatedAt = updatedAt
    }

    public static let placeholder = WidgetWeatherSnapshot(
        locationName: "Brownstown Township",
        stateCode: "MI",
        temperatureC: nil,
        feelsLikeC: nil,
        highC: nil,
        lowC: nil,
        condition: .unknown,
        conditionText: "Open StormScope to load live data",
        humidityPercent: nil,
        windSpeedMs: nil,
        windDirectionDeg: nil,
        pressureHPa: nil,
        precipitationProbabilityPercent: nil,
        isDaytime: true,
        activeAlertCount: 0,
        topAlertEvent: nil,
        topAlertSeverity: nil,
        topAlertExpires: nil,
        preferredUnitSystem: .imperial,
        origin: .unavailable,
        sourceName: "Awaiting Refresh",
        updatedAt: Date()
    )
}

#if canImport(ActivityKit) && os(iOS)
public struct StormScopeActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var headline: String
        public var eventType: String
        public var severityRaw: String
        public var temperatureText: String
        public var windText: String
        public var areaSummary: String
        public var expiresAt: Date?
        public var updatedAt: Date

        public init(
            headline: String,
            eventType: String,
            severityRaw: String,
            temperatureText: String,
            windText: String,
            areaSummary: String,
            expiresAt: Date?,
            updatedAt: Date = Date()
        ) {
            self.headline = headline
            self.eventType = eventType
            self.severityRaw = severityRaw
            self.temperatureText = temperatureText
            self.windText = windText
            self.areaSummary = areaSummary
            self.expiresAt = expiresAt
            self.updatedAt = updatedAt
        }
    }

    public var locationName: String
    public var officeCode: String

    public init(locationName: String, officeCode: String) {
        self.locationName = locationName
        self.officeCode = officeCode
    }
}
#endif
