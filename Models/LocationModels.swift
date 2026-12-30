import Foundation
import CoreLocation

public struct WeatherLocation: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var subtitle: String
    public var county: String?
    public var stateCode: String
    public var latitude: Double
    public var longitude: Double
    public var nwsOffice: String?
    public var countyZoneID: String?
    public var forecastZoneID: String?
    public var radarStationID: String?
    public var isFavorite: Bool
    public var isDefault: Bool
    public var isCurrentGPS: Bool
    public var sortOrder: Int

    public init(
        id: String = UUID().uuidString,
        name: String,
        subtitle: String = "",
        county: String? = nil,
        stateCode: String = "MI",
        latitude: Double,
        longitude: Double,
        nwsOffice: String? = nil,
        countyZoneID: String? = nil,
        forecastZoneID: String? = nil,
        radarStationID: String? = nil,
        isFavorite: Bool = false,
        isDefault: Bool = false,
        isCurrentGPS: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.county = county
        self.stateCode = stateCode
        self.latitude = latitude
        self.longitude = longitude
        self.nwsOffice = nwsOffice
        self.countyZoneID = countyZoneID
        self.forecastZoneID = forecastZoneID
        self.radarStationID = radarStationID
        self.isFavorite = isFavorite
        self.isDefault = isDefault
        self.isCurrentGPS = isCurrentGPS
        self.sortOrder = sortOrder
    }

    public var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    public var displayTitle: String {
        if subtitle.isEmpty { return name }
        return "\(name), \(stateCode)"
    }
}

public struct GeocodingResult: Identifiable, Codable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let admin1: String?
    public let admin2: String?
    public let country: String?
    public let countryCode: String?
    public let latitude: Double
    public let longitude: Double
    public let elevation: Double?
    public let population: Int?

    public var displaySubtitle: String {
        [admin2, admin1, countryCode].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    public func toWeatherLocation() -> WeatherLocation {
        WeatherLocation(
            id: "geo-\(id)",
            name: name,
            subtitle: displaySubtitle,
            county: admin2,
            stateCode: stateAbbreviation(from: admin1) ?? countryCode ?? "",
            latitude: latitude,
            longitude: longitude
        )
    }

    private func stateAbbreviation(from name: String?) -> String? {
        guard let name else { return nil }
        let map: [String: String] = [
            "Alabama": "AL", "Alaska": "AK", "Arizona": "AZ", "Arkansas": "AR", "California": "CA",
            "Colorado": "CO", "Connecticut": "CT", "Delaware": "DE", "Florida": "FL", "Georgia": "GA",
            "Hawaii": "HI", "Idaho": "ID", "Illinois": "IL", "Indiana": "IN", "Iowa": "IA",
            "Kansas": "KS", "Kentucky": "KY", "Louisiana": "LA", "Maine": "ME", "Maryland": "MD",
            "Massachusetts": "MA", "Michigan": "MI", "Minnesota": "MN", "Mississippi": "MS",
            "Missouri": "MO", "Montana": "MT", "Nebraska": "NE", "Nevada": "NV", "New Hampshire": "NH",
            "New Jersey": "NJ", "New Mexico": "NM", "New York": "NY", "North Carolina": "NC",
            "North Dakota": "ND", "Ohio": "OH", "Oklahoma": "OK", "Oregon": "OR", "Pennsylvania": "PA",
            "Rhode Island": "RI", "South Carolina": "SC", "South Dakota": "SD", "Tennessee": "TN",
            "Texas": "TX", "Utah": "UT", "Vermont": "VT", "Virginia": "VA", "Washington": "WA",
            "West Virginia": "WV", "Wisconsin": "WI", "Wyoming": "WY"
        ]
        return map[name] ?? String(name.prefix(2)).uppercased()
    }
}

public struct CountyPreset: Identifiable, Hashable, Sendable {
    public let id: String          // NWS UGC county code, e.g. MIC163
    public let sameCode: String    // SAME 6-digit code, e.g. 026163
    public let name: String
    public let stateCode: String
    public let latitude: Double
    public let longitude: Double
    public let wfo: String
}

/// Official Southeast Michigan & Downriver communities/counties served by NWS Detroit/Pontiac (DTX).
public enum SoutheastMichiganPresets {
    public static let communities: [WeatherLocation] = [
        WeatherLocation(id: "semi-brownstown", name: "Brownstown Township", subtitle: "Wayne County, MI", county: "Wayne County", stateCode: "MI", latitude: 42.1389, longitude: -83.2419, nwsOffice: "DTX", countyZoneID: "MIC163", forecastZoneID: "MIZ076", radarStationID: "KDTX", isFavorite: true, isDefault: true, sortOrder: 0),
        WeatherLocation(id: "semi-flatrock", name: "Flat Rock", subtitle: "Wayne County, MI", county: "Wayne County", stateCode: "MI", latitude: 42.0964, longitude: -83.2922, nwsOffice: "DTX", countyZoneID: "MIC163", forecastZoneID: "MIZ076", radarStationID: "KDTX", sortOrder: 1),
        WeatherLocation(id: "semi-riverview", name: "Riverview", subtitle: "Wayne County, MI", county: "Wayne County", stateCode: "MI", latitude: 42.1742, longitude: -83.1794, nwsOffice: "DTX", countyZoneID: "MIC163", forecastZoneID: "MIZ076", radarStationID: "KDTX", sortOrder: 2),
        WeatherLocation(id: "semi-woodhaven", name: "Woodhaven", subtitle: "Wayne County, MI", county: "Wayne County", stateCode: "MI", latitude: 42.1389, longitude: -83.2416, nwsOffice: "DTX", countyZoneID: "MIC163", forecastZoneID: "MIZ076", radarStationID: "KDTX", isFavorite: true, sortOrder: 3),
        WeatherLocation(id: "semi-trenton", name: "Trenton", subtitle: "Wayne County, MI", county: "Wayne County", stateCode: "MI", latitude: 42.1395, longitude: -83.1783, nwsOffice: "DTX", countyZoneID: "MIC163", forecastZoneID: "MIZ076", radarStationID: "KDTX", sortOrder: 4),
        WeatherLocation(id: "semi-southgate", name: "Southgate", subtitle: "Wayne County, MI", county: "Wayne County", stateCode: "MI", latitude: 42.2145, longitude: -83.1941, nwsOffice: "DTX", countyZoneID: "MIC163", forecastZoneID: "MIZ076", radarStationID: "KDTX", sortOrder: 5),
        WeatherLocation(id: "semi-wyandotte", name: "Wyandotte", subtitle: "Wayne County, MI", county: "Wayne County", stateCode: "MI", latitude: 42.2142, longitude: -83.1499, nwsOffice: "DTX", countyZoneID: "MIC163", forecastZoneID: "MIZ076", radarStationID: "KDTX", sortOrder: 6),
        WeatherLocation(id: "semi-monroe", name: "Monroe", subtitle: "Monroe County, MI", county: "Monroe County", stateCode: "MI", latitude: 41.9164, longitude: -83.3977, nwsOffice: "DTX", countyZoneID: "MIC115", forecastZoneID: "MIZ083", radarStationID: "KDTX", sortOrder: 7),
        WeatherLocation(id: "semi-detroit", name: "Detroit", subtitle: "Wayne County, MI", county: "Wayne County", stateCode: "MI", latitude: 42.3314, longitude: -83.0458, nwsOffice: "DTX", countyZoneID: "MIC163", forecastZoneID: "MIZ076", radarStationID: "KDTX", isFavorite: true, sortOrder: 8)
    ]

    public static let counties: [CountyPreset] = [
        CountyPreset(id: "MIC163", sameCode: "026163", name: "Wayne County", stateCode: "MI", latitude: 42.28, longitude: -83.26, wfo: "DTX"),
        CountyPreset(id: "MIC115", sameCode: "026115", name: "Monroe County", stateCode: "MI", latitude: 41.92, longitude: -83.52, wfo: "DTX"),
        CountyPreset(id: "MIC125", sameCode: "026125", name: "Oakland County", stateCode: "MI", latitude: 42.66, longitude: -83.38, wfo: "DTX"),
        CountyPreset(id: "MIC099", sameCode: "026099", name: "Macomb County", stateCode: "MI", latitude: 42.69, longitude: -82.93, wfo: "DTX"),
        CountyPreset(id: "MIC161", sameCode: "026161", name: "Washtenaw County", stateCode: "MI", latitude: 42.25, longitude: -83.84, wfo: "DTX"),
        CountyPreset(id: "MIC147", sameCode: "026147", name: "St. Clair County", stateCode: "MI", latitude: 42.91, longitude: -82.68, wfo: "DTX"),
        CountyPreset(id: "MIC093", sameCode: "026093", name: "Livingston County", stateCode: "MI", latitude: 42.60, longitude: -83.91, wfo: "DTX")
    ]

    public static let regionalStations = ["KDTW", "KONZ", "KDET", "KTTF", "KPTK", "KARB", "KMTC"]
}
