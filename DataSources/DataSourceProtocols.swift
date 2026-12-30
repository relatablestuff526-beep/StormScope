import Foundation

public protocol NWSAlertDataSourceProtocol: Sendable {
    func fetchActiveAlerts(area: String?, point: (Double, Double)?) async throws -> [WeatherAlert]
    func fetchCountyGeometry(zoneID: String) async throws -> [AlertPolygon]
}

public protocol RadarDataSourceProtocol: Sendable {
    func fetchFrames(for product: RadarProduct) async throws -> [RadarFrame]
    func fetchStationInfo(stationID: String) async throws -> RadarStationInfo
}

public protocol SatelliteDataSourceProtocol: Sendable {
    func fetchAsset(sector: SatelliteSector, band: SatelliteBand, animated: Bool) async throws -> SatelliteAsset
}

public protocol GeocodingDataSourceProtocol: Sendable {
    func searchLocations(query: String) async throws -> [GeocodingResult]
}

public protocol AviationWeatherDataSourceProtocol: Sendable {
    func fetchMETARs(stationIDs: [String]) async throws -> [METARObservation]
}

public protocol ForecastDiscussionDataSourceProtocol: Sendable {
    func fetchLatestAFD(officeCode: String) async throws -> ForecastDiscussion
}

public protocol UpperAirDataSourceProtocol: Sendable {
    func fetchUpperAir(location: WeatherLocation) async throws -> AtmosphericAnalysisBundle
}
