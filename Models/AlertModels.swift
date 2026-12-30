import Foundation
import CoreLocation

public enum AlertSeverity: String, Codable, CaseIterable, Comparable, Sendable {
    case extreme = "Extreme"
    case severe = "Severe"
    case moderate = "Moderate"
    case minor = "Minor"
    case unknown = "Unknown"

    private var rank: Int {
        switch self {
        case .extreme: return 4
        case .severe: return 3
        case .moderate: return 2
        case .minor: return 1
        case .unknown: return 0
        }
    }

    public static func < (lhs: AlertSeverity, rhs: AlertSeverity) -> Bool {
        lhs.rank < rhs.rank
    }

    public static func from(_ raw: String?) -> AlertSeverity {
        guard let raw = raw?.lowercased() else { return .unknown }
        if raw.contains("extreme") { return .extreme }
        if raw.contains("severe") { return .severe }
        if raw.contains("moderate") { return .moderate }
        if raw.contains("minor") { return .minor }
        return .unknown
    }
}

public enum AlertCategory: String, Codable, CaseIterable, Sendable {
    case tornado = "Tornado"
    case severeThunderstorm = "Severe Thunderstorm"
    case flood = "Flood"
    case winter = "Winter / Ice"
    case wind = "Wind"
    case marine = "Marine"
    case advisory = "Advisory / Statement"
    case other = "Other"

    public static func classify(event: String) -> AlertCategory {
        let e = event.lowercased()
        if e.contains("tornado") { return .tornado }
        if e.contains("severe thunderstorm") { return .severeThunderstorm }
        if e.contains("flood") { return .flood }
        if e.contains("winter") || e.contains("blizzard") || e.contains("ice storm") || e.contains("snow") || e.contains("freeze") || e.contains("wind chill") || e.contains("cold") { return .winter }
        if e.contains("high wind") || e.contains("wind advisory") || e.contains("gale") { return .wind }
        if e.contains("marine") || e.contains("small craft") || e.contains("rip current") || e.contains("lakeshore") { return .marine }
        if e.contains("advisory") || e.contains("statement") || e.contains("outlook") { return .advisory }
        return .other
    }

    public var sfSymbol: String {
        switch self {
        case .tornado: return "tornado"
        case .severeThunderstorm: return "cloud.bolt.rain.fill"
        case .flood: return "water.waves"
        case .winter: return "snowflake"
        case .wind: return "wind"
        case .marine: return "ferry.fill"
        case .advisory: return "exclamationmark.bubble.fill"
        case .other: return "exclamationmark.triangle.fill"
        }
    }
}

public struct AlertCoordinate: Codable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    public var clLocation: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

public struct AlertPolygon: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let coordinates: [AlertCoordinate]

    public init(id: String = UUID().uuidString, coordinates: [AlertCoordinate]) {
        self.id = id
        self.coordinates = coordinates
    }
}

public struct WeatherAlert: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let event: String
    public let category: AlertCategory
    public let severity: AlertSeverity
    public let urgency: String
    public let certainty: String
    public let status: String
    public let messageType: String
    public let senderName: String
    public let areaDesc: String
    public let affectedZones: [String]
    public let sameCodes: [String]
    public let ugcCodes: [String]
    public let sent: Date?
    public let effective: Date?
    public let onset: Date?
    public let expires: Date?
    public let ends: Date?
    public let headline: String?
    public let descriptionText: String
    public let instruction: String?
    public let response: String?
    public let webURL: URL?
    public let polygons: [AlertPolygon]

    public var isWarning: Bool {
        event.lowercased().contains("warning")
    }

    public var isWatch: Bool {
        event.lowercased().contains("watch")
    }

    public var isExpired: Bool {
        guard let exp = ends ?? expires else { return false }
        return exp < Date()
    }

    public var wfoCode: String? {
        if let first = affectedZones.first, first.contains("/zones/") {
            return String(first.suffix(6)).prefix(2).description
        }
        return nil
    }
}
