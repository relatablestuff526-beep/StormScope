import Foundation
import Observation

public enum AppHub: String, CaseIterable, Identifiable, Codable, Sendable {
    case commandCenter = "Command"
    case radar = "Radar"
    case severeWeather = "Severe"
    case forecastLab = "Forecast"
    case satellite = "Satellite"
    case atmosphericLab = "Atmos Lab"
    case observations = "SKYWARN"
    case weatherRadio = "Radio"
    case referenceLibrary = "Library"
    case dataCenter = "System"

    public var id: String { rawValue }

    public var fullTitle: String {
        switch self {
        case .commandCenter: return "Weather Command Center"
        case .radar: return "Advanced Radar"
        case .severeWeather: return "Severe Weather Center"
        case .forecastLab: return "Forecast Laboratory"
        case .satellite: return "Satellite & Imagery"
        case .atmosphericLab: return "Atmospheric Laboratory"
        case .observations: return "Observation & SKYWARN"
        case .weatherRadio: return "Weather Radio & Comms"
        case .referenceLibrary: return "Meteorology Library"
        case .dataCenter: return "Data & System Center"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .commandCenter: return "gauge.with.dots.needle.33percent"
        case .radar: return "dot.radiowaves.left.and.right"
        case .severeWeather: return "exclamationmark.triangle.fill"
        case .forecastLab: return "chart.xyaxis.line"
        case .satellite: return "globe.americas.fill"
        case .atmosphericLab: return "function"
        case .observations: return "binoculars.fill"
        case .weatherRadio: return "radio.fill"
        case .referenceLibrary: return "books.vertical.fill"
        case .dataCenter: return "server.rack"
        }
    }

    public static let primaryTabs: [AppHub] = [.commandCenter, .radar, .severeWeather, .forecastLab]
}

@MainActor
@Observable
public final class AppState {
    private let defaults = UserDefaults.standard

    public var selectedHub: AppHub = .commandCenter
    public var selectedLocation: WeatherLocation {
        didSet { persistSelectedLocation() }
    }
    public var unitSystem: UnitSystem {
        didSet {
            defaults.set(unitSystem.rawValue, forKey: "pref.unitSystem")
            unitPreferences = UnitPreferences.preset(unitSystem)
        }
    }
    public var unitPreferences: UnitPreferences
    public var colorTheme: AppColorTheme {
        didSet { defaults.set(colorTheme.rawValue, forKey: "pref.colorTheme") }
    }
    public var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: "pref.haptics")
            StormHaptics.isEnabled = hapticsEnabled
        }
    }
    public var autoRefreshMinutes: Int {
        didSet { defaults.set(autoRefreshMinutes, forKey: "pref.autoRefreshMin") }
    }
    public var alertNotificationsEnabled: Bool {
        didSet { defaults.set(alertNotificationsEnabled, forKey: "pref.alertNotifs") }
    }
    public var warningsOnlyNotifications: Bool {
        didSet { defaults.set(warningsOnlyNotifications, forKey: "pref.warningsOnly") }
    }
    public var minimumAlertSeverity: AlertSeverity {
        didSet { defaults.set(minimumAlertSeverity.rawValue, forKey: "pref.minSeverity") }
    }
    public var monitoredCountyUGCs: Set<String> {
        didSet { defaults.set(Array(monitoredCountyUGCs), forKey: "pref.monitoredUGCs") }
    }
    public var dashboardOrder: [DashboardModule] {
        didSet {
            defaults.set(dashboardOrder.map(\.rawValue), forKey: "pref.dashboardOrder")
        }
    }
    public var hiddenDashboardModules: Set<DashboardModule> {
        didSet {
            defaults.set(hiddenDashboardModules.map(\.rawValue), forKey: "pref.dashboardHidden")
        }
    }

    public var activeAlertCount: Int = 0
    public var showLocationSheet: Bool = false
    public var showGlobalSearch: Bool = false
    public var showSettingsSheet: Bool = false
    public var showAllHubsSheet: Bool = false

    public init() {
        let sysRaw = defaults.string(forKey: "pref.unitSystem") ?? UnitSystem.imperial.rawValue
        let sys = UnitSystem(rawValue: sysRaw) ?? .imperial
        self.unitSystem = sys
        self.unitPreferences = UnitPreferences.preset(sys)

        let themeRaw = defaults.string(forKey: "pref.colorTheme") ?? AppColorTheme.dark.rawValue
        self.colorTheme = AppColorTheme(rawValue: themeRaw) ?? .dark

        let haptics = defaults.object(forKey: "pref.haptics") as? Bool ?? true
        self.hapticsEnabled = haptics
        StormHaptics.isEnabled = haptics

        self.autoRefreshMinutes = defaults.object(forKey: "pref.autoRefreshMin") as? Int ?? 15
        self.alertNotificationsEnabled = defaults.bool(forKey: "pref.alertNotifs")
        self.warningsOnlyNotifications = defaults.bool(forKey: "pref.warningsOnly")

        let sevRaw = defaults.string(forKey: "pref.minSeverity") ?? AlertSeverity.moderate.rawValue
        self.minimumAlertSeverity = AlertSeverity(rawValue: sevRaw) ?? .moderate

        let storedUGCs = defaults.stringArray(forKey: "pref.monitoredUGCs") ?? ["MIC163", "MIC115", "MIC125", "MIC099"]
        self.monitoredCountyUGCs = Set(storedUGCs)

        let savedOrderRaw = defaults.stringArray(forKey: "pref.dashboardOrder") ?? []
        var order = savedOrderRaw.compactMap(DashboardModule.init(rawValue:))
        for m in DashboardModule.allCases where !order.contains(m) {
            order.append(m)
        }
        self.dashboardOrder = order

        let hiddenRaw = defaults.stringArray(forKey: "pref.dashboardHidden") ?? []
        self.hiddenDashboardModules = Set(hiddenRaw.compactMap(DashboardModule.init(rawValue:)))

        if let data = defaults.data(forKey: "pref.selectedLocation"),
           let loc = try? JSONDecoder().decode(WeatherLocation.self, from: data) {
            self.selectedLocation = loc
        } else {
            self.selectedLocation = SoutheastMichiganPresets.communities.first!
        }
    }

    public func selectLocation(_ location: WeatherLocation) {
        selectedLocation = location
        showLocationSheet = false
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme == "stormscope" else { return }
        let target = (url.host ?? url.path.replacingOccurrences(of: "/", with: "")).lowercased()
        switch target {
        case "command", "home": selectedHub = .commandCenter
        case "radar": selectedHub = .radar
        case "severe", "alerts": selectedHub = .severeWeather
        case "forecast", "afd": selectedHub = .forecastLab
        case "satellite": selectedHub = .satellite
        case "lab", "calculators": selectedHub = .atmosphericLab
        case "observations", "skywarn": selectedHub = .observations
        case "radio": selectedHub = .weatherRadio
        case "library": selectedHub = .referenceLibrary
        case "system", "diagnostics": selectedHub = .dataCenter
        default: break
        }
    }

    private func persistSelectedLocation() {
        if let encoded = try? JSONEncoder().encode(selectedLocation) {
            defaults.set(encoded, forKey: "pref.selectedLocation")
        }
    }
}
