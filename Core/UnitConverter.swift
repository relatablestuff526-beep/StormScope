import Foundation

public enum UnitSystem: String, Codable, CaseIterable, Identifiable, Sendable {
    case imperial = "Imperial"
    case metric = "Metric"
    case aviation = "Aviation"

    public var id: String { rawValue }
}

public enum TemperatureUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case fahrenheit = "°F"
    case celsius = "°C"
    case kelvin = "K"

    public var id: String { rawValue }
}

public enum WindSpeedUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case mph = "mph"
    case kmh = "km/h"
    case ms = "m/s"
    case knots = "kt"

    public var id: String { rawValue }
}

public enum PressureUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case inHg = "inHg"
    case hPa = "hPa"
    case mb = "mb"
    case mmHg = "mmHg"
    case psi = "psi"

    public var id: String { rawValue }
}

public enum PrecipitationUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case inches = "in"
    case millimeters = "mm"

    public var id: String { rawValue }
}

public enum DistanceUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case miles = "mi"
    case kilometers = "km"
    case nauticalMiles = "NM"

    public var id: String { rawValue }
}

public struct UnitPreferences: Codable, Hashable, Sendable {
    public var temperature: TemperatureUnit
    public var windSpeed: WindSpeedUnit
    public var pressure: PressureUnit
    public var precipitation: PrecipitationUnit
    public var distance: DistanceUnit

    public init(
        temperature: TemperatureUnit = .fahrenheit,
        windSpeed: WindSpeedUnit = .mph,
        pressure: PressureUnit = .inHg,
        precipitation: PrecipitationUnit = .inches,
        distance: DistanceUnit = .miles
    ) {
        self.temperature = temperature
        self.windSpeed = windSpeed
        self.pressure = pressure
        self.precipitation = precipitation
        self.distance = distance
    }

    public static let imperial = UnitPreferences()
    public static let metric = UnitPreferences(
        temperature: .celsius,
        windSpeed: .kmh,
        pressure: .hPa,
        precipitation: .millimeters,
        distance: .kilometers
    )
    public static let aviation = UnitPreferences(
        temperature: .celsius,
        windSpeed: .knots,
        pressure: .inHg,
        precipitation: .inches,
        distance: .nauticalMiles
    )

    public static func preset(_ system: UnitSystem) -> UnitPreferences {
        switch system {
        case .imperial: return .imperial
        case .metric: return .metric
        case .aviation: return .aviation
        }
    }
}

/// Pure, canonical SI-backed meteorological unit conversion utilities.
/// Internally StormScope stores weather values in SI/standard scientific units:
/// °C for temperature, m/s for wind speed, hPa for pressure, mm for precipitation, km for visibility/distance, m for elevation.
public enum StormUnitConverter {
    // MARK: Temperature
    public static func celsiusToFahrenheit(_ c: Double) -> Double { c * 9.0 / 5.0 + 32.0 }
    public static func fahrenheitToCelsius(_ f: Double) -> Double { (f - 32.0) * 5.0 / 9.0 }
    public static func celsiusToKelvin(_ c: Double) -> Double { c + 273.15 }
    public static func kelvinToCelsius(_ k: Double) -> Double { k - 273.15 }

    public static func convertTemperature(_ value: Double, from: TemperatureUnit, to: TemperatureUnit) -> Double {
        let c: Double
        switch from {
        case .celsius: c = value
        case .fahrenheit: c = fahrenheitToCelsius(value)
        case .kelvin: c = kelvinToCelsius(value)
        }
        switch to {
        case .celsius: return c
        case .fahrenheit: return celsiusToFahrenheit(c)
        case .kelvin: return celsiusToKelvin(c)
        }
    }

    // MARK: Wind Speed (canonical: m/s)
    public static func msToMph(_ ms: Double) -> Double { ms * 2.2369362920544 }
    public static func mphToMs(_ mph: Double) -> Double { mph / 2.2369362920544 }
    public static func msToKmh(_ ms: Double) -> Double { ms * 3.6 }
    public static func kmhToMs(_ kmh: Double) -> Double { kmh / 3.6 }
    public static func msToKnots(_ ms: Double) -> Double { ms * 1.9438444924406 }
    public static func knotsToMs(_ kt: Double) -> Double { kt / 1.9438444924406 }

    public static func convertWind(_ value: Double, from: WindSpeedUnit, to: WindSpeedUnit) -> Double {
        let ms: Double
        switch from {
        case .ms: ms = value
        case .mph: ms = mphToMs(value)
        case .kmh: ms = kmhToMs(value)
        case .knots: ms = knotsToMs(value)
        }
        switch to {
        case .ms: return ms
        case .mph: return msToMph(ms)
        case .kmh: return msToKmh(ms)
        case .knots: return msToKnots(ms)
        }
    }

    // MARK: Pressure (canonical: hPa == mb)
    public static func hPaToInHg(_ hPa: Double) -> Double { hPa * 0.029529983071445 }
    public static func inHgToHPa(_ inHg: Double) -> Double { inHg / 0.029529983071445 }
    public static func hPaToMmHg(_ hPa: Double) -> Double { hPa * 0.75006157584566 }
    public static func mmHgToHPa(_ mmHg: Double) -> Double { mmHg / 0.75006157584566 }
    public static func hPaToPsi(_ hPa: Double) -> Double { hPa * 0.014503773773 }
    public static func psiToHPa(_ psi: Double) -> Double { psi / 0.014503773773 }
    public static func paToHPa(_ pa: Double) -> Double { pa / 100.0 }

    public static func convertPressure(_ value: Double, from: PressureUnit, to: PressureUnit) -> Double {
        let hPa: Double
        switch from {
        case .hPa, .mb: hPa = value
        case .inHg: hPa = inHgToHPa(value)
        case .mmHg: hPa = mmHgToHPa(value)
        case .psi: hPa = psiToHPa(value)
        }
        switch to {
        case .hPa, .mb: return hPa
        case .inHg: return hPaToInHg(hPa)
        case .mmHg: return hPaToMmHg(hPa)
        case .psi: return hPaToPsi(hPa)
        }
    }

    // MARK: Precipitation (canonical: mm)
    public static func mmToInches(_ mm: Double) -> Double { mm / 25.4 }
    public static func inchesToMm(_ inches: Double) -> Double { inches * 25.4 }

    // MARK: Distance / Visibility (canonical: km)
    public static func kmToMiles(_ km: Double) -> Double { km * 0.62137119223733 }
    public static func milesToKm(_ miles: Double) -> Double { miles / 0.62137119223733 }
    public static func kmToNauticalMiles(_ km: Double) -> Double { km * 0.53995680345572 }
    public static func metersToFeet(_ m: Double) -> Double { m * 3.2808398950131 }
    public static func feetToMeters(_ ft: Double) -> Double { ft / 3.2808398950131 }

    // MARK: Compass Direction
    public static func cardinalDirection(fromDegrees degrees: Double?) -> String {
        guard let degrees else { return "--" }
        let normalized = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let labels = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        let idx = Int((normalized + 11.25) / 22.5) % 16
        return labels[idx]
    }

    public static func degrees(fromCardinal text: String?) -> Double? {
        guard let clean = text?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() else { return nil }
        let map: [String: Double] = [
            "N": 0, "NNE": 22.5, "NE": 45, "ENE": 67.5,
            "E": 90, "ESE": 112.5, "SE": 135, "SSE": 157.5,
            "S": 180, "SSW": 202.5, "SW": 225, "WSW": 247.5,
            "W": 270, "WNW": 292.5, "NW": 315, "NNW": 337.5
        ]
        return map[clean]
    }

    // MARK: Formatted Readouts from Canonical SI Values
    public static func formatTemperature(_ celsius: Double?, prefs: UnitPreferences, includeUnit: Bool = true, decimals: Int = 0) -> String {
        guard let c = celsius else { return "--" }
        let val = convertTemperature(c, from: .celsius, to: prefs.temperature)
        let num = String(format: "%.\(decimals)f", val)
        return includeUnit ? "\(num)\(prefs.temperature.rawValue)" : "\(num)°"
    }

    public static func formatWind(_ metersPerSecond: Double?, prefs: UnitPreferences, decimals: Int = 0) -> String {
        guard let ms = metersPerSecond else { return "--" }
        let val = convertWind(ms, from: .ms, to: prefs.windSpeed)
        return String(format: "%.\(decimals)f %@", val, prefs.windSpeed.rawValue)
    }

    public static func formatPressure(_ hPa: Double?, prefs: UnitPreferences) -> String {
        guard let p = hPa else { return "--" }
        let val = convertPressure(p, from: .hPa, to: prefs.pressure)
        switch prefs.pressure {
        case .inHg: return String(format: "%.2f inHg", val)
        case .hPa: return String(format: "%.0f hPa", val)
        case .mb: return String(format: "%.0f mb", val)
        case .mmHg: return String(format: "%.0f mmHg", val)
        case .psi: return String(format: "%.2f psi", val)
        }
    }

    public static func formatPrecipitation(_ mm: Double?, prefs: UnitPreferences) -> String {
        guard let mm else { return "--" }
        switch prefs.precipitation {
        case .inches: return String(format: "%.2f in", mmToInches(mm))
        case .millimeters: return String(format: "%.1f mm", mm)
        }
    }

    public static func formatVisibility(_ km: Double?, prefs: UnitPreferences) -> String {
        guard let km else { return "--" }
        switch prefs.distance {
        case .miles: return String(format: "%.1f mi", kmToMiles(km))
        case .kilometers: return String(format: "%.1f km", km)
        case .nauticalMiles: return String(format: "%.1f NM", kmToNauticalMiles(km))
        }
    }

    public static func formatAltitude(_ meters: Double?, prefs: UnitPreferences) -> String {
        guard let meters else { return "--" }
        if prefs.distance == .kilometers {
            return String(format: "%.0f m", meters)
        } else {
            return String(format: "%.0f ft", metersToFeet(meters))
        }
    }
}
