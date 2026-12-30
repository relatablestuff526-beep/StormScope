import Foundation

public enum SatelliteSector: String, Codable, CaseIterable, Identifiable, Sendable {
    case greatLakes = "cgl"
    case upperMidwest = "umv"
    case northeast = "ne"
    case conus = "CONUS"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .greatLakes: return "Great Lakes"
        case .upperMidwest: return "Upper Midwest"
        case .northeast: return "Northeast"
        case .conus: return "CONUS"
        }
    }

    public func stillSizeFilename() -> String {
        self == .conus ? "1250x750.jpg" : "1200x1200.jpg"
    }

    public func pathSegment() -> String {
        self == .conus ? "CONUS" : "SECTOR/\(rawValue)"
    }

    public func animatedGIFName(band: SatelliteBand) -> String? {
        guard self != .conus else { return nil }
        switch band {
        case .geoColor, .cleanIR, .upperWaterVapor:
            return "GOES19-\(rawValue.uppercased())-\(band.gifToken)-600x600.gif"
        default:
            return nil
        }
    }
}

public enum SatelliteBand: String, Codable, CaseIterable, Identifiable, Sendable {
    case geoColor = "GEOCOLOR"
    case redVisible = "02"
    case cleanIR = "13"
    case upperWaterVapor = "08"
    case midWaterVapor = "09"
    case sandwich = "Sandwich"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .geoColor: return "GeoColor (Vis/IR)"
        case .redVisible: return "Band 02 Visible"
        case .cleanIR: return "Band 13 Clean IR"
        case .upperWaterVapor: return "Band 08 Upper WV"
        case .midWaterVapor: return "Band 09 Mid WV"
        case .sandwich: return "Sandwich RGB"
        }
    }

    public var shortName: String {
        switch self {
        case .geoColor: return "GeoColor"
        case .redVisible: return "Visible"
        case .cleanIR: return "Clean IR"
        case .upperWaterVapor: return "Upper WV"
        case .midWaterVapor: return "Mid WV"
        case .sandwich: return "Sandwich"
        }
    }

    public var gifToken: String {
        switch self {
        case .geoColor: return "GEOCOLOR"
        case .cleanIR: return "13"
        case .upperWaterVapor: return "08"
        default: return rawValue
        }
    }

    public var explanation: String {
        switch self {
        case .geoColor:
            return "Multispectral daytime true-color and nighttime IR composite. Shows low clouds, snow cover, smoke plumes, and city lights beneath clear skies."
        case .redVisible:
            return "0.64 µm high-resolution red visible channel (daytime only). Excels at revealing cumulus texture, fog boundaries, lake-effect snow bands, and overshooting tops."
        case .cleanIR:
            return "10.3 µm clean longwave infrared window (24/7). Measures cloud-top brightness temperature — colder, brighter/enhanced tops indicate taller convective storms."
        case .upperWaterVapor:
            return "6.2 µm upper-level water vapor channel (~200–400 hPa). Highlights upper troughs, jet streaks, dry slots, and mid-latitude moisture transport."
        case .midWaterVapor:
            return "6.9 µm mid-level water vapor channel (~300–600 hPa). Useful for tracking mid-tropospheric shortwaves and dry air entrainment."
        case .sandwich:
            return "Blends high-res visible texture with color-enhanced infrared cloud-top temperatures to highlight severe thunderstorm updraft cores and anvil structure."
        }
    }

    public var bestFor: String {
        switch self {
        case .geoColor: return "All-purpose situational awareness (day & night)."
        case .redVisible: return "Daytime cloud structure, fog burn-off, lake-effect bands."
        case .cleanIR: return "Overnight storm tops, cold front clouds, convective cooling."
        case .upperWaterVapor: return "Jet stream troughs, ridge axes, dry air intrusions."
        case .midWaterVapor: return "Shortwave tracking & dryline/entrainment setup."
        case .sandwich: return "Severe convective overshooting tops & storm intensity."
        }
    }
}

public struct SatelliteAsset: Identifiable, Hashable, Sendable {
    public var id: String { "\(sector.rawValue)-\(band.rawValue)-\(animated)" }
    public let sector: SatelliteSector
    public let band: SatelliteBand
    public let imageURL: URL
    public let animated: Bool
    public let imageData: Data?
    public let lastModified: Date?
    public let freshness: FreshnessMetadata
}
