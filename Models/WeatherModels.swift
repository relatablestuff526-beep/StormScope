import Foundation

public enum WeatherConditionCode: String, Codable, Hashable, Sendable {
    case clear, mainlyClear, partlyCloudy, overcast
    case fog, drizzle, freezingDrizzle, rainLight, rainModerate, rainHeavy, freezingRain
    case snowLight, snowModerate, snowHeavy, snowGrains, sleet
    case thunderstorm, thunderstormHail
    case unknown

    public var label: String {
        switch self {
        case .clear: return "Clear"
        case .mainlyClear: return "Mostly Clear"
        case .partlyCloudy: return "Partly Cloudy"
        case .overcast: return "Overcast"
        case .fog: return "Fog"
        case .drizzle: return "Drizzle"
        case .freezingDrizzle: return "Freezing Drizzle"
        case .rainLight: return "Light Rain"
        case .rainModerate: return "Rain"
        case .rainHeavy: return "Heavy Rain"
        case .freezingRain: return "Freezing Rain"
        case .snowLight: return "Light Snow"
        case .snowModerate: return "Snow"
        case .snowHeavy: return "Heavy Snow"
        case .snowGrains: return "Snow Grains"
        case .sleet: return "Sleet / Mix"
        case .thunderstorm: return "Thunderstorm"
        case .thunderstormHail: return "Severe T-Storm / Hail"
        case .unknown: return "Unknown"
        }
    }

    public func sfSymbol(isDaytime: Bool = true) -> String {
        switch self {
        case .clear: return isDaytime ? "sun.max.fill" : "moon.stars.fill"
        case .mainlyClear: return isDaytime ? "sun.max" : "moon.fill"
        case .partlyCloudy: return isDaytime ? "cloud.sun.fill" : "cloud.moon.fill"
        case .overcast: return "cloud.fill"
        case .fog: return "cloud.fog.fill"
        case .drizzle: return "cloud.drizzle.fill"
        case .freezingDrizzle, .freezingRain, .sleet: return "cloud.sleet.fill"
        case .rainLight: return "cloud.rain.fill"
        case .rainModerate: return "cloud.rain.fill"
        case .rainHeavy: return "cloud.heavyrain.fill"
        case .snowLight, .snowGrains: return "cloud.snow.fill"
        case .snowModerate, .snowHeavy: return "snowflake"
        case .thunderstorm: return "cloud.bolt.rain.fill"
        case .thunderstormHail: return "cloud.bolt.fill"
        case .unknown: return "questionmark.circle"
        }
    }

    public static func fromWMO(_ code: Int?) -> WeatherConditionCode {
        guard let code else { return .unknown }
        switch code {
        case 0: return .clear
        case 1: return .mainlyClear
        case 2: return .partlyCloudy
        case 3: return .overcast
        case 45, 48: return .fog
        case 51, 53, 55: return .drizzle
        case 56, 57: return .freezingDrizzle
        case 61: return .rainLight
        case 63: return .rainModerate
        case 65: return .rainHeavy
        case 66, 67: return .freezingRain
        case 71: return .snowLight
        case 73: return .snowModerate
        case 75: return .snowHeavy
        case 77: return .snowGrains
        case 80: return .rainLight
        case 81: return .rainModerate
        case 82: return .rainHeavy
        case 85: return .snowLight
        case 86: return .snowHeavy
        case 95: return .thunderstorm
        case 96, 99: return .thunderstormHail
        default: return .unknown
        }
    }

    public static func fromNWSText(_ text: String?) -> WeatherConditionCode {
        guard let t = text?.lowercased(), !t.isEmpty else { return .unknown }
        if t.contains("thunder") && t.contains("hail") { return .thunderstormHail }
        if t.contains("thunder") || t.contains("t-storm") { return .thunderstorm }
        if t.contains("freezing rain") { return .freezingRain }
        if t.contains("freezing drizzle") { return .freezingDrizzle }
        if t.contains("sleet") || t.contains("wintry mix") || (t.contains("rain") && t.contains("snow")) { return .sleet }
        if t.contains("heavy snow") || t.contains("blizzard") { return .snowHeavy }
        if t.contains("snow") || t.contains("flurries") { return .snowLight }
        if t.contains("heavy rain") { return .rainHeavy }
        if t.contains("drizzle") { return .drizzle }
        if t.contains("rain") || t.contains("shower") { return .rainModerate }
        if t.contains("fog") || t.contains("mist") || t.contains("haze") { return .fog }
        if t.contains("overcast") || (t.contains("cloudy") && !t.contains("partly") && !t.contains("mostly")) { return .overcast }
        if t.contains("mostly cloudy") { return .overcast }
        if t.contains("partly cloudy") || t.contains("partly sunny") { return .partlyCloudy }
        if t.contains("mostly clear") || t.contains("mostly sunny") { return .mainlyClear }
        if t.contains("clear") || t.contains("sunny") || t.contains("fair") { return .clear }
        return .unknown
    }
}

/// Canonical SI weather bundle (temp in °C, wind in m/s, pressure in hPa, precip in mm, visibility in km).
public struct CurrentConditions: Codable, Hashable, Sendable {
    public var temperatureC: Double?
    public var feelsLikeC: Double?
    public var condition: WeatherConditionCode
    public var conditionText: String
    public var humidityPercent: Double?
    public var dewPointC: Double?
    public var windSpeedMs: Double?
    public var windDirectionDeg: Double?
    public var windGustMs: Double?
    public var pressureHPa: Double?
    public var pressureTrendHPa3h: Double?
    public var visibilityKm: Double?
    public var cloudCoverPercent: Double?
    public var uvIndex: Double?
    public var precipitationLastHourMm: Double?
    public var precipitationProbabilityPercent: Double?
    public var isDaytime: Bool
    public var stationID: String?
    public var observationTime: Date?
    public var rawSourceLabel: String

    public init(
        temperatureC: Double? = nil,
        feelsLikeC: Double? = nil,
        condition: WeatherConditionCode = .unknown,
        conditionText: String = "Unavailable",
        humidityPercent: Double? = nil,
        dewPointC: Double? = nil,
        windSpeedMs: Double? = nil,
        windDirectionDeg: Double? = nil,
        windGustMs: Double? = nil,
        pressureHPa: Double? = nil,
        pressureTrendHPa3h: Double? = nil,
        visibilityKm: Double? = nil,
        cloudCoverPercent: Double? = nil,
        uvIndex: Double? = nil,
        precipitationLastHourMm: Double? = nil,
        precipitationProbabilityPercent: Double? = nil,
        isDaytime: Bool = true,
        stationID: String? = nil,
        observationTime: Date? = nil,
        rawSourceLabel: String = "Unavailable"
    ) {
        self.temperatureC = temperatureC
        self.feelsLikeC = feelsLikeC
        self.condition = condition
        self.conditionText = conditionText
        self.humidityPercent = humidityPercent
        self.dewPointC = dewPointC
        self.windSpeedMs = windSpeedMs
        self.windDirectionDeg = windDirectionDeg
        self.windGustMs = windGustMs
        self.pressureHPa = pressureHPa
        self.pressureTrendHPa3h = pressureTrendHPa3h
        self.visibilityKm = visibilityKm
        self.cloudCoverPercent = cloudCoverPercent
        self.uvIndex = uvIndex
        self.precipitationLastHourMm = precipitationLastHourMm
        self.precipitationProbabilityPercent = precipitationProbabilityPercent
        self.isDaytime = isDaytime
        self.stationID = stationID
        self.observationTime = observationTime
        self.rawSourceLabel = rawSourceLabel
    }
}

public struct HourlyForecastPoint: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let time: Date
    public let temperatureC: Double?
    public let feelsLikeC: Double?
    public let dewPointC: Double?
    public let humidityPercent: Double?
    public let precipitationProbabilityPercent: Double?
    public let precipitationMm: Double?
    public let windSpeedMs: Double?
    public let windDirectionDeg: Double?
    public let windGustMs: Double?
    public let pressureHPa: Double?
    public let cloudCoverPercent: Double?
    public let visibilityKm: Double?
    public let uvIndex: Double?
    public let condition: WeatherConditionCode
    public let conditionText: String
    public let isDaytime: Bool
    public let source: String

    public init(
        time: Date,
        temperatureC: Double? = nil,
        feelsLikeC: Double? = nil,
        dewPointC: Double? = nil,
        humidityPercent: Double? = nil,
        precipitationProbabilityPercent: Double? = nil,
        precipitationMm: Double? = nil,
        windSpeedMs: Double? = nil,
        windDirectionDeg: Double? = nil,
        windGustMs: Double? = nil,
        pressureHPa: Double? = nil,
        cloudCoverPercent: Double? = nil,
        visibilityKm: Double? = nil,
        uvIndex: Double? = nil,
        condition: WeatherConditionCode = .unknown,
        conditionText: String = "",
        isDaytime: Bool = true,
        source: String = "Open-Meteo"
    ) {
        self.id = "\(source)-\(Int(time.timeIntervalSince1970))"
        self.time = time
        self.temperatureC = temperatureC
        self.feelsLikeC = feelsLikeC
        self.dewPointC = dewPointC
        self.humidityPercent = humidityPercent
        self.precipitationProbabilityPercent = precipitationProbabilityPercent
        self.precipitationMm = precipitationMm
        self.windSpeedMs = windSpeedMs
        self.windDirectionDeg = windDirectionDeg
        self.windGustMs = windGustMs
        self.pressureHPa = pressureHPa
        self.cloudCoverPercent = cloudCoverPercent
        self.visibilityKm = visibilityKm
        self.uvIndex = uvIndex
        self.condition = condition
        self.conditionText = conditionText.isEmpty ? condition.label : conditionText
        self.isDaytime = isDaytime
        self.source = source
    }
}

public struct DailyForecastPoint: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let date: Date
    public let tempMaxC: Double?
    public let tempMinC: Double?
    public let condition: WeatherConditionCode
    public let conditionText: String
    public let detailedSummary: String?
    public let precipitationProbabilityMaxPercent: Double?
    public let precipitationSumMm: Double?
    public let windSpeedMaxMs: Double?
    public let windGustMaxMs: Double?
    public let windDirectionDominantDeg: Double?
    public let uvIndexMax: Double?
    public let sunrise: Date?
    public let sunset: Date?
    public let source: String

    public init(
        date: Date,
        tempMaxC: Double? = nil,
        tempMinC: Double? = nil,
        condition: WeatherConditionCode = .unknown,
        conditionText: String = "",
        detailedSummary: String? = nil,
        precipitationProbabilityMaxPercent: Double? = nil,
        precipitationSumMm: Double? = nil,
        windSpeedMaxMs: Double? = nil,
        windGustMaxMs: Double? = nil,
        windDirectionDominantDeg: Double? = nil,
        uvIndexMax: Double? = nil,
        sunrise: Date? = nil,
        sunset: Date? = nil,
        source: String = "Open-Meteo"
    ) {
        self.id = "\(source)-\(Int(date.timeIntervalSince1970))"
        self.date = date
        self.tempMaxC = tempMaxC
        self.tempMinC = tempMinC
        self.condition = condition
        self.conditionText = conditionText.isEmpty ? condition.label : conditionText
        self.detailedSummary = detailedSummary
        self.precipitationProbabilityMaxPercent = precipitationProbabilityMaxPercent
        self.precipitationSumMm = precipitationSumMm
        self.windSpeedMaxMs = windSpeedMaxMs
        self.windGustMaxMs = windGustMaxMs
        self.windDirectionDominantDeg = windDirectionDominantDeg
        self.uvIndexMax = uvIndexMax
        self.sunrise = sunrise
        self.sunset = sunset
        self.source = source
    }
}

public struct AirQualitySnapshot: Codable, Hashable, Sendable {
    public let usAQI: Int?
    public let pm25: Double?
    public let pm10: Double?
    public let ozone: Double?
    public let no2: Double?
    public let so2: Double?
    public let co: Double?
    public let uvIndex: Double?
    public let timestamp: Date?

    public var categoryLabel: String {
        guard let usAQI else { return "Unavailable" }
        switch usAQI {
        case 0...50: return "Good"
        case 51...100: return "Moderate"
        case 101...150: return "Sensitive Groups"
        case 151...200: return "Unhealthy"
        case 201...300: return "Very Unhealthy"
        default: return "Hazardous"
        }
    }
}

public struct METARObservation: Identifiable, Codable, Hashable, Sendable {
    public var id: String { "\(icaoId)-\(Int((obsTime ?? Date()).timeIntervalSince1970))" }
    public let icaoId: String
    public let stationName: String?
    public let obsTime: Date?
    public let tempC: Double?
    public let dewPointC: Double?
    public let windDirDeg: Double?
    public let windSpeedMs: Double?
    public let windGustMs: Double?
    public let visibilityKm: Double?
    public let visibilityRaw: String?
    public let altimeterHPa: Double?
    public let flightCategory: String?
    public let weatherString: String?
    public let rawOb: String
    public let latitude: Double?
    public let longitude: Double?
}

public struct NWSPointMetadata: Codable, Hashable, Sendable {
    public let cwa: String
    public let gridId: String
    public let gridX: Int
    public let gridY: Int
    public let forecastURL: URL
    public let forecastHourlyURL: URL
    public let observationStationsURL: URL
    public let countyZoneURL: String?
    public let forecastZoneURL: String?
    public let radarStation: String?
}

public struct WeatherBundle: Codable, Hashable, Sendable {
    public let locationID: String
    public let timeZoneIdentifier: String
    public let current: CurrentConditions
    public let hourly: [HourlyForecastPoint]
    public let nwsHourly: [HourlyForecastPoint]
    public let daily: [DailyForecastPoint]
    public let nwsDetailedPeriods: [DailyForecastPoint]
    public let recentHistory: [HourlyForecastPoint]
    public let airQuality: AirQualitySnapshot?
    public let metar: METARObservation?
    public let nwsMeta: NWSPointMetadata?
    public let freshness: FreshnessMetadata
    public let sourceNotes: [String]
}
