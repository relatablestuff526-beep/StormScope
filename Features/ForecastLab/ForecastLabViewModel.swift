import Foundation
import Observation

@MainActor
@Observable
public final class ForecastLabViewModel {
    public var weatherBundle: WeatherBundle?
    public var comparison: ForecastComparisonBundle?
    public var afd: ForecastDiscussion?
    public var selectedModels: Set<ForecastModelType> = Set(ForecastModelType.allCases)
    public var selectedMetric: ComparisonMetric = .temperature
    public var selectedTab: Int = 0 // 0 = Model Compare, 1 = Hourly Matrix, 2 = NWS AFD
    public var isLoading: Bool = false
    public var error: StormScopeError?

    public enum ComparisonMetric: String, CaseIterable, Identifiable, Sendable {
        case temperature = "Temp"
        case precipitation = "Precip"
        case wind = "Wind"
        public var id: String { rawValue }
    }

    private let repository: WeatherRepository

    public init(repository: WeatherRepository = .shared) {
        self.repository = repository
    }

    public func load(location: WeatherLocation, forceRefresh: Bool = false) async {
        isLoading = true
        error = nil
        do {
            async let wxTask = repository.loadWeatherBundle(for: location, forceRefresh: forceRefresh)
            async let modTask = repository.loadModelComparison(for: location, forceRefresh: forceRefresh)
            let wfo = location.nwsOffice ?? StormConstants.dtxOfficeCode
            async let afdTask = try? repository.loadAFD(officeCode: wfo, forceRefresh: forceRefresh)

            weatherBundle = try await wxTask
            comparison = try await modTask
            afd = await afdTask
        } catch let err as StormScopeError {
            error = err
        } catch {
            self.error = .unknown(source: "Forecast Lab", detail: error.localizedDescription)
        }
        isLoading = false
    }

    public func spreadSummary(prefs: UnitPreferences) -> (tempRange: String, precipRange: String, windRange: String)? {
        guard let comp = comparison else { return nil }
        let active = comp.points.filter { selectedModels.contains($0.model) && $0.time >= Date() && $0.time <= Date().addingTimeInterval(48 * 3600) }
        guard !active.isEmpty else { return nil }

        // Group by timestamp and average peak inter-model spread across next 48 hours
        let grouped = Dictionary(grouping: active, by: { $0.time })
        var tempSpreads: [Double] = []
        var precipSpreads: [Double] = []
        var windSpreads: [Double] = []

        for (_, pts) in grouped {
            let temps = pts.compactMap(\.temperatureC)
            if temps.count >= 2 { tempSpreads.append((temps.max()! - temps.min()!)) }
            let precips = pts.compactMap(\.precipitationMm)
            if precips.count >= 2 { precipSpreads.append((precips.max()! - precips.min()!)) }
            let winds = pts.compactMap(\.windSpeedMs)
            if winds.count >= 2 { windSpreads.append((winds.max()! - winds.min()!)) }
        }

        let avgTempDeltaC = tempSpreads.isEmpty ? 0 : tempSpreads.reduce(0, +) / Double(tempSpreads.count)
        let maxPrecipDeltaMm = precipSpreads.max() ?? 0
        let avgWindDeltaMs = windSpreads.isEmpty ? 0 : windSpreads.reduce(0, +) / Double(windSpreads.count)

        let tempText: String
        if prefs.temperature == .fahrenheit {
            tempText = String(format: "±%.1f°F", avgTempDeltaC * 9.0 / 5.0)
        } else {
            tempText = String(format: "±%.1f°C", avgTempDeltaC)
        }
        let precipText = StormUnitConverter.formatPrecipitation(maxPrecipDeltaMm, prefs: prefs)
        let windText = StormUnitConverter.formatWind(avgWindDeltaMs, prefs: prefs, decimals: 1)
        return (tempText, precipText, windText)
    }
}
