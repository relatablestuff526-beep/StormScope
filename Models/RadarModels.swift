import Foundation

public enum RadarProduct: String, Codable, CaseIterable, Identifiable, Sendable {
    case iemNexradBase = "IEM NEXRAD Base (N0Q)"
    case rainViewerComposite = "RainViewer Global Radar"
    case noaaMRMSBase = "NOAA MRMS Base Reflectivity"
    case noaaMRMSComposite = "NOAA MRMS Composite"
    case iemQ2Precip1h = "IEM MRMS 1-Hr Precip"
    case iemQ2Precip24h = "IEM MRMS 24-Hr Precip"

    public var id: String { rawValue }

    public var shortName: String {
        switch self {
        case .iemNexradBase: return "NEXRAD N0Q"
        case .rainViewerComposite: return "Global"
        case .noaaMRMSBase: return "MRMS Base"
        case .noaaMRMSComposite: return "MRMS Comp"
        case .iemQ2Precip1h: return "Precip 1h"
        case .iemQ2Precip24h: return "Precip 24h"
        }
    }

    public var sourceAttribution: String {
        switch self {
        case .iemNexradBase: return "Iowa Environmental Mesonet (NEXRAD N0Q)"
        case .rainViewerComposite: return "RainViewer Public Radar Tiles"
        case .noaaMRMSBase, .noaaMRMSComposite: return "NOAA / NCEP OpenGeo MRMS WMS"
        case .iemQ2Precip1h, .iemQ2Precip24h: return "Iowa Environmental Mesonet (Q2/MRMS)"
        }
    }

    public var supportsTimeLoop: Bool {
        switch self {
        case .iemNexradBase, .rainViewerComposite: return true
        default: return false
        }
    }

    public var limitationNote: String? {
        switch self {
        case .noaaMRMSBase, .noaaMRMSComposite:
            return "Public WMS provides latest composite snapshot only (no multi-frame loop in this free layer)."
        case .iemQ2Precip1h, .iemQ2Precip24h:
            return "Accumulation estimate reflects latest rolling radar-derived rainfall window."
        default:
            return nil
        }
    }

    public var legendTitle: String {
        switch self {
        case .iemQ2Precip1h: return "1-Hour Radar Precip (in)"
        case .iemQ2Precip24h: return "24-Hour Radar Precip (in)"
        default: return "Reflectivity (dBZ)"
        }
    }

    public var legendStops: [(label: String, hex: String)] {
        switch self {
        case .iemQ2Precip1h, .iemQ2Precip24h:
            return [
                ("0.01", "#60A5FA"), ("0.25", "#22C55E"), ("0.50", "#EAB308"),
                ("1.0", "#F97316"), ("2.0", "#EF4444"), ("4.0+", "#C026D3")
            ]
        default:
            return [
                ("5", "#04E9E7"), ("20", "#019FF4"), ("30", "#00C800"),
                ("45", "#FDF802"), ("55", "#FD9500"), ("65", "#FD0000"), ("70+", "#F800FD")
            ]
        }
    }
}

public struct RadarFrame: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let timestamp: Date
    public let product: RadarProduct
    /// XYZ template string (`{z}`, `{x}`, `{y}`) or sentinel `wms:...` handled by `RadarTileOverlay`.
    public let tileURLTemplate: String
    public let isPast: Bool
}

public struct RadarStationInfo: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let latitude: Double
    public let longitude: Double
    public let elevationMeters: Double?
}

public struct StormTrackVector: Codable, Hashable, Sendable {
    public let speedMs: Double
    public let headingDegrees: Double // direction moving TOWARDS
    public let sourceDescription: String
    public let origin: DataSourceOrigin
}
