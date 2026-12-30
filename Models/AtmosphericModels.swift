import Foundation

public struct PressureLevelSample: Identifiable, Codable, Hashable, Sendable {
    public var id: Int { pressureHPa }
    public let pressureHPa: Int
    public let temperatureC: Double?
    public let geopotentialHeightM: Double?
    public let windSpeedMs: Double?
    public let windDirectionDeg: Double?
}

public struct InversionLayer: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let bottomHPa: Int
    public let topHPa: Int
    public let bottomTempC: Double
    public let topTempC: Double
    public let warmingDeltaC: Double
}

public struct UpperAirHour: Identifiable, Codable, Hashable, Sendable {
    public var id: Date { time }
    public let time: Date
    public let surfaceTempC: Double?
    public let surfaceDewPointC: Double?
    public let surfaceWindSpeedMs: Double?
    public let surfaceWindDirDeg: Double?
    public let surfacePressureHPa: Double?
    public let capeJkg: Double?
    public let cinJkg: Double?
    public let liftedIndex: Double?
    public let freezingLevelM: Double?
    public let levels: [PressureLevelSample]
}

public struct AtmosphericIngredientCheck: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let measuredSummary: String
    public let status: String // "Favorable", "Marginal", "Limited", "Unavailable"
    public let detail: String
    public let origin: DataSourceOrigin
}

public struct AtmosphericAnalysisBundle: Codable, Hashable, Sendable {
    public let locationID: String
    public let hours: [UpperAirHour]
    public let freshness: FreshnessMetadata
}
