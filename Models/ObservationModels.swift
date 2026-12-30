import Foundation

public enum SkywarnPhenomenon: String, Codable, CaseIterable, Identifiable, Sendable {
    case clear = "Clear / Fair"
    case rain = "Rain / Heavy Rain"
    case hail = "Hail"
    case thunderstorm = "Thunderstorm"
    case highWind = "High Wind / Damage"
    case funnelOrTornado = "Funnel / Tornado"
    case wallCloud = "Wall Cloud / Rotation"
    case flooding = "Flooding / Flash Flood"
    case snow = "Snow / Heavy Snow"
    case freezingRain = "Freezing Rain / Ice"
    case fog = "Dense Fog"
    case other = "Other"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .clear: return "sun.max.fill"
        case .rain: return "cloud.heavyrain.fill"
        case .hail: return "cloud.hail.fill"
        case .thunderstorm: return "cloud.bolt.rain.fill"
        case .highWind: return "wind"
        case .funnelOrTornado: return "tornado"
        case .wallCloud: return "hurricane"
        case .flooding: return "water.waves"
        case .snow: return "snowflake"
        case .freezingRain: return "cloud.sleet.fill"
        case .fog: return "cloud.fog.fill"
        case .other: return "eye.fill"
        }
    }
}

public enum ObservationExportFormat: String, CaseIterable, Identifiable, Sendable {
    case csv = "CSV"
    case json = "JSON"
    case text = "SKYWARN Log (.txt)"

    public var id: String { rawValue }

    public var fileExtension: String {
        switch self {
        case .csv: return "csv"
        case .json: return "json"
        case .text: return "txt"
        }
    }
}

public struct SpotterChecklistSection: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let category: String
    public let sfSymbol: String
    public let reportingThreshold: String
    public let safetyNote: String
    public let checklistItems: [String]
}

public enum SkywarnReferenceData {
    public static let sections: [SpotterChecklistSection] = [
        SpotterChecklistSection(
            id: "tornado",
            title: "Tornado & Funnel Clouds",
            category: "Life-Threatening",
            sfSymbol: "tornado",
            reportingThreshold: "Immediate report for any tornado, funnel cloud, or rotating wall cloud with debris/ground contact.",
            safetyNote: "Never chase blindly or position yourself in the storm path. Observe from a sturdy shelter with clear escape routes.",
            checklistItems: [
                "Exact time (local & UTC) and duration",
                "Specific location (cross streets, city, county, distance/direction from landmark)",
                "Ground contact confirmed? Debris cloud or swirling dust visible?",
                "Direction of movement and approximate width/shape",
                "Note visible structural damage only when safe after storm passes"
            ]
        ),
        SpotterChecklistSection(
            id: "hail",
            title: "Hail Reports",
            category: "Severe Criteria ≥ 1.00\"",
            sfSymbol: "cloud.hail.fill",
            reportingThreshold: "NWS severe criterion is 1.00 inch (quarter size) or larger. Always report hail of any size during active warnings.",
            safetyNote: "Wait until hail completely stops before stepping outside to measure.",
            checklistItems: [
                "Measure largest stones with a ruler (avoid estimating solely from memory)",
                "Reference standard objects: Pea (0.25\"), Marble (0.50\"), Penny (0.75\"), Nickel (0.88\"), Quarter (1.00\"), Golf Ball (1.75\"), Baseball (2.75\")",
                "Report start/end time and whether stones were accumulating on ground",
                "Photograph hail next to a ruler or coin for scale"
            ]
        ),
        SpotterChecklistSection(
            id: "wind",
            title: "Wind Gusts & Damage",
            category: "Severe Criteria ≥ 58 mph",
            sfSymbol: "wind",
            reportingThreshold: "Measured or reliably estimated gusts ≥ 58 mph (50 kt), or any structural/tree/power-line wind damage.",
            safetyNote: "Stay clear of downed power lines — assume every downed line is energized.",
            checklistItems: [
                "Distinguish measured anemometer gust vs. estimated damage indicator",
                "Specify tree diameter (e.g., branches ≥ 2\" vs. uprooted mature oak) and health (dead vs. healthy)",
                "Note structural damage (shingles, siding, fence, roof uplift, barn/outbuilding)",
                "Exact street intersection, city, and county"
            ]
        ),
        SpotterChecklistSection(
            id: "flooding",
            title: "Flooding & Flash Flooding",
            category: "Hydrological",
            sfSymbol: "water.waves",
            reportingThreshold: "Water over roadways, rapidly rising creeks/streams, stalled vehicles, or water entering structures.",
            safetyNote: "Turn Around, Don't Drown. Never drive or walk through moving floodwaters.",
            checklistItems: [
                "Road name, nearest cross street, and whether road is closed/impassable",
                "Estimated water depth relative to curb, tire, or guardrail (do not wade in)",
                "Whether water is standing or swiftly flowing",
                "Any creek/river bank overflow or basement/structural flooding"
            ]
        ),
        SpotterChecklistSection(
            id: "rainfall",
            title: "Heavy Rainfall",
            category: "Hydrological",
            sfSymbol: "cloud.rain.fill",
            reportingThreshold: "Typically ≥ 1.00\" in 1 hour, ≥ 2.00\" in 3–6 hours, or locally requested totals from NWS DTX.",
            safetyNote: "Keep manual rain gauges clear of trees, rooflines, and sprinklers.",
            checklistItems: [
                "Exact measured rainfall amount (to 0.01\" if using a CoCoRaHS/standard gauge)",
                "Measurement time window (e.g., 1 hr, 6 hr, storm total)",
                "Gauge type (manual cylinder vs. tipping bucket automated)"
            ]
        ),
        SpotterChecklistSection(
            id: "snow",
            title: "Snowfall",
            category: "Winter Weather",
            sfSymbol: "snowflake",
            reportingThreshold: "Measured accumulation ≥ 1\"/hr, storm totals ≥ 4\", or significant drifting/whiteout conditions.",
            safetyNote: "Use a flat, level snowboard away from drifting and heat vents.",
            checklistItems: [
                "Take 3–4 measurements away from drifts and average to the nearest 0.1\"",
                "Clear the snowboard after recording incremental intervals (e.g., 6-hour totals)",
                "Report liquid-equivalent water content if melted/measured",
                "Note visibility reduction or blowing/drifting snow on highways"
            ]
        ),
        SpotterChecklistSection(
            id: "ice",
            title: "Freezing Rain & Ice Accumulation",
            category: "Winter Weather",
            sfSymbol: "cloud.sleet.fill",
            reportingThreshold: "Any measurable ice glaze on roads, trees, or power lines — especially ≥ 0.10\" radial accumulation.",
            safetyNote: "Avoid icy roads and standing beneath ice-laden tree limbs or utility wires.",
            checklistItems: [
                "Measure thickness on a horizontal elevated surface (deck railing/twig) rather than wet ground",
                "Note precipitation type transitions (sleet vs. freezing rain)",
                "Report broken limbs, power outages, or glazed untreated road conditions"
            ]
        )
    ]

    public static let officialChannels: [(title: String, detail: String, url: String?)] = [
        ("NWS Detroit/Pontiac (DTX) SKYWARN", "Official local spotter program & report guidance for Southeast Michigan. Phone: (248) 620-9804 (public/non-emergency).", "https://www.weather.gov/dtx/skywarn"),
        ("NWS Storm Report Submission", "Submit weather reports directly via NWS DTX Storm Report web portal during active weather.", "https://www.weather.gov/dtx/"),
        ("NOAA NSSL mPING Project", "Free anonymous precipitation-type & hail crowdsource app operated by NOAA National Severe Storms Lab.", "https://mping.nssl.noaa.gov/"),
        ("Emergency Services (911)", "For life-threatening emergencies, trapped persons, downed live power lines, or immediate rescue needs.", nil)
    ]
}
