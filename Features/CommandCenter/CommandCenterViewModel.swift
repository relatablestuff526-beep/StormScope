import Foundation
import SwiftData
import Observation
#if canImport(WidgetKit)
import WidgetKit
#endif

public enum DashboardModule: String, Codable, CaseIterable, Identifiable, Sendable {
    case metricsGrid = "Atmospheric Metrics"
    case windAndPressure = "Wind & Pressure Dials"
    case hourlyChart = "24-Hour Temperature & Dew Point"
    case precipTimeline = "Precipitation Timeline"
    case windChart = "Wind & Gust Forecast"
    case pressureHistory = "Pressure Trend & Local History"
    case sevenDay = "7-Day & NWS Narrative"
    case sunMoonAQ = "Sun, Moon & Air Quality"
    case southeastMI = "Southeast Michigan / DTX"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .metricsGrid: return "square.grid.2x2.fill"
        case .windAndPressure: return "gauge.with.dots.needle.33percent"
        case .hourlyChart: return "chart.xyaxis.line"
        case .precipTimeline: return "cloud.rain.fill"
        case .windChart: return "wind"
        case .pressureHistory: return "clock.arrow.circlepath"
        case .sevenDay: return "calendar"
        case .sunMoonAQ: return "aqi.medium"
        case .southeastMI: return "map.fill"
        }
    }
}

@MainActor
@Observable
public final class CommandCenterViewModel {
    public var bundle: WeatherBundle?
    public var localAlerts: [WeatherAlert] = []
    public var regionalMETARs: [METARObservation] = []
    public var isLoading: Bool = false
    public var lastError: StormScopeError?
    public var selectedForecastTab: Int = 0 // 0 = 7-Day, 1 = NWS Narrative

    private let repository: WeatherRepository

    public init(repository: WeatherRepository = .shared) {
        self.repository = repository
    }

    public func load(
        location: WeatherLocation,
        unitSystem: UnitSystem,
        modelContext: ModelContext?,
        forceRefresh: Bool = false
    ) async {
        isLoading = bundle == nil || forceRefresh
        lastError = nil

        do {
            let fetched = try await repository.loadWeatherBundle(for: location, forceRefresh: forceRefresh)
            self.bundle = fetched

            // Persist local snapshot to SwiftData weather history
            if let ctx = modelContext {
                let rec = StoredWeatherSnapshotRecord(
                    locationID: location.id,
                    recordedAt: fetched.current.observationTime ?? Date(),
                    temperatureC: fetched.current.temperatureC,
                    dewPointC: fetched.current.dewPointC,
                    humidityPercent: fetched.current.humidityPercent,
                    windSpeedMs: fetched.current.windSpeedMs,
                    pressureHPa: fetched.current.pressureHPa,
                    precipitationMm: fetched.current.precipitationLastHourMm,
                    conditionText: fetched.current.conditionText,
                    sourceName: fetched.freshness.sourceName
                )
                ctx.insert(rec)
                try? ctx.save()
            }

            // Load active alerts near location (non-fatal if offline)
            if let alertsResult = try? await repository.loadAlerts(
                area: location.stateCode.count == 2 ? location.stateCode : nil,
                point: location.stateCode.count == 2 ? nil : (location.latitude, location.longitude),
                forceRefresh: forceRefresh
            ) {
                self.localAlerts = filterAlertsRelevant(alertsResult.alerts, to: location)
            }

            // Load SE Michigan METARs when viewing Michigan / DTX area
            if location.stateCode == "MI" || location.nwsOffice == "DTX" {
                if let metars = try? await repository.loadRegionalMETARs() {
                    self.regionalMETARs = metars
                }
            }

            // Update WidgetKit snapshot
            let topAlert = localAlerts.first
            let today = fetched.daily.first
            let snapshot = WidgetWeatherSnapshot(
                locationName: location.name,
                stateCode: location.stateCode,
                temperatureC: fetched.current.temperatureC,
                feelsLikeC: fetched.current.feelsLikeC,
                highC: today?.tempMaxC,
                lowC: today?.tempMinC,
                condition: fetched.current.condition,
                conditionText: fetched.current.conditionText,
                humidityPercent: fetched.current.humidityPercent,
                windSpeedMs: fetched.current.windSpeedMs,
                windDirectionDeg: fetched.current.windDirectionDeg,
                pressureHPa: fetched.current.pressureHPa,
                precipitationProbabilityPercent: fetched.current.precipitationProbabilityPercent,
                isDaytime: fetched.current.isDaytime,
                activeAlertCount: localAlerts.count,
                topAlertEvent: topAlert?.event,
                topAlertSeverity: topAlert?.severity,
                topAlertExpires: topAlert?.ends ?? topAlert?.expires,
                preferredUnitSystem: unitSystem,
                origin: fetched.freshness.origin,
                sourceName: fetched.freshness.sourceName,
                updatedAt: Date()
            )
            WidgetSnapshotStore.save(snapshot)
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            #endif
        } catch let err as StormScopeError {
            self.lastError = err
        } catch {
            self.lastError = .unknown(source: "Command Center", detail: error.localizedDescription)
        }

        isLoading = false
    }

    private func filterAlertsRelevant(_ alerts: [WeatherAlert], to location: WeatherLocation) -> [WeatherAlert] {
        guard let countyZone = location.countyZoneID else {
            if let countyName = location.county?.replacingOccurrences(of: " County", with: "") {
                return alerts.filter { $0.areaDesc.localizedCaseInsensitiveContains(countyName) }
            }
            return Array(alerts.prefix(3))
        }
        return alerts.filter { alert in
            alert.ugcCodes.contains(countyZone)
                || alert.affectedZones.contains { $0.hasSuffix("/\(countyZone)") }
                || (location.county.map { alert.areaDesc.localizedCaseInsensitiveContains($0.replacingOccurrences(of: " County", with: "")) } ?? false)
        }
    }
}
