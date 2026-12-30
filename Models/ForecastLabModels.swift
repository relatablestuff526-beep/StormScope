import Foundation

public enum ForecastModelType: String, Codable, CaseIterable, Identifiable, Sendable {
    case gfs = "gfs_seamless"
    case icon = "icon_seamless"
    case gem = "gem_seamless"
    case ecmwf = "ecmwf_ifs025"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gfs: return "NOAA GFS"
        case .icon: return "DWD ICON"
        case .gem: return "ECCC GEM"
        case .ecmwf: return "ECMWF IFS 0.25°"
        }
    }

    public var shortName: String {
        switch self {
        case .gfs: return "GFS"
        case .icon: return "ICON"
        case .gem: return "GEM"
        case .ecmwf: return "ECMWF"
        }
    }

    public var originAgency: String {
        switch self {
        case .gfs: return "NOAA / NCEP (USA)"
        case .icon: return "Deutscher Wetterdienst (Germany)"
        case .gem: return "Environment Canada (Canada)"
        case .ecmwf: return "ECMWF Open Data (Europe)"
        }
    }

    public var colorHex: String {
        switch self {
        case .gfs: return "#38BDF8"
        case .icon: return "#A78BFA"
        case .gem: return "#34D399"
        case .ecmwf: return "#FBBF24"
        }
    }
}

public struct ModelComparisonPoint: Identifiable, Codable, Hashable, Sendable {
    public var id: String { "\(model.rawValue)-\(Int(time.timeIntervalSince1970))" }
    public let model: ForecastModelType
    public let time: Date
    public let temperatureC: Double?
    public let precipitationMm: Double?
    public let windSpeedMs: Double?
}

public struct ForecastComparisonBundle: Codable, Hashable, Sendable {
    public let locationID: String
    public let points: [ModelComparisonPoint]
    public let freshness: FreshnessMetadata
    public let availableModels: [ForecastModelType]
}

public struct ForecastDiscussion: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let issuingOffice: String
    public let wmoCollectiveID: String?
    public let issuanceTime: Date?
    public let productName: String
    public let productText: String
    public let freshness: FreshnessMetadata

    public var parsedSections: [(title: String, body: String)] {
        let normalized = productText.replacingOccurrences(of: "\r\n", with: "\n")
        let pattern = #"\.([A-Z0-9][A-Z0-9 /&-]{2,40})\.\.\."#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return [("Discussion", normalized)]
        }
        let ns = normalized as NSString
        let matches = regex.matches(in: normalized, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else {
            return [("Discussion", normalized.trimmingCharacters(in: .whitespacesAndNewlines))]
        }
        var sections: [(String, String)] = []
        for (i, match) in matches.enumerated() {
            let title = ns.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespaces)
            let start = match.range.location + match.range.length
            let end = i + 1 < matches.count ? matches[i + 1].range.location : ns.length
            let body = ns.substring(with: NSRange(location: start, length: max(0, end - start)))
                .replacingOccurrences(of: "&&", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !body.isEmpty {
                sections.append((title, body))
            }
        }
        return sections
    }
}
