import Foundation

/// Central configuration constants, verified public endpoints, and Southeast Michigan presets.
public enum StormConstants {
    public static let appName = "StormScope"
    public static let bundleIdentifier = "com.stormscope.app"
    public static let appGroupIdentifier = "group.com.stormscope.app"
    public static let userAgent = "StormScope/1.0 (iOS Meteorology Workstation; contact: stormscope-support@example.invalid)"
    public static let appVersion: String = {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }()
    public static let buildNumber: String = {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }()

    // Verified unauthenticated public endpoints
    public static let nwsBaseURL = URL(string: "https://api.weather.gov")!
    public static let openMeteoForecastURL = URL(string: "https://api.open-meteo.com/v1/forecast")!
    public static let openMeteoAirQualityURL = URL(string: "https://air-quality-api.open-meteo.com/v1/air-quality")!
    public static let openMeteoGeocodingURL = URL(string: "https://geocoding-api.open-meteo.com/v1/search")!
    public static let aviationWeatherBaseURL = URL(string: "https://aviationweather.gov/api/data")!
    public static let rainViewerMetaURL = URL(string: "https://api.rainviewer.com/public/weather-maps.json")!
    public static let iemTileBaseURL = "https://mesonet.agron.iastate.edu/cache/tile.py/1.0.0"
    public static let noaaMRMSWMSBaseURL = "https://opengeo.ncep.noaa.gov/geoserver/conus"
    public static let goes19BaseURL = "https://cdn.star.nesdis.noaa.gov/GOES19/ABI"
    public static let goes16FallbackBaseURL = "https://cdn.star.nesdis.noaa.gov/GOES16/ABI"

    // Default cache TTLs (seconds)
    public static let currentWeatherCacheTTL: TimeInterval = 300       // 5 min
    public static let forecastCacheTTL: TimeInterval = 900             // 15 min
    public static let alertsCacheTTL: TimeInterval = 120               // 2 min
    public static let afdCacheTTL: TimeInterval = 1800                 // 30 min
    public static let satelliteCacheTTL: TimeInterval = 300            // 5 min
    public static let radarMetaCacheTTL: TimeInterval = 180            // 3 min
    public static let metarCacheTTL: TimeInterval = 300                // 5 min
    public static let airQualityCacheTTL: TimeInterval = 1800          // 30 min
    public static let modelComparisonCacheTTL: TimeInterval = 3600     // 60 min

    // NWS Detroit/Pontiac (DTX) Office Info
    public static let dtxOfficeCode = "DTX"
    public static let dtxOfficeName = "NWS Detroit/Pontiac, MI"
    public static let dtxAddress = "9200 White Lake Road, White Lake, MI 48386"
    public static let dtxPhone = "(248) 620-9804"
    public static let dtxRadarID = "KDTX"
    public static let dtxRadarLatitude = 42.69999
    public static let dtxRadarLongitude = -83.47166
    public static let dtxWebsite = URL(string: "https://www.weather.gov/dtx/")!
    public static let skywarnDTXURL = URL(string: "https://www.weather.gov/dtx/skywarn")!

    // Safety Disclaimers
    public static let emergencyDisclaimer =
        "StormScope is an informational meteorology tool and does NOT replace Wireless Emergency Alerts (WEA), NOAA Weather Radio, outdoor sirens, or instructions from local emergency management."
    public static let radioHardwareDisclaimer =
        "iPhones do not contain a VHF 162 MHz receiver and cannot directly tune NOAA Weather Radio broadcasts or transmit EAS/SAME signals without dedicated external radio hardware."
    public static let skywarnSafetyDisclaimer =
        "Never place yourself in danger to observe severe weather. StormScope does not automatically submit SKYWARN spotter reports to the National Weather Service; use official NWS phone, web, radio, or mPING channels."
}
