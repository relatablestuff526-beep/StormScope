import Foundation

/// Aviation Weather Center public METAR endpoint (`aviationweather.gov/api/data/metar`).
/// Handles variable `visib` JSON types (String `"10+"` vs numeric Double).
public struct AviationWeatherDataSource: AviationWeatherDataSourceProtocol, Sendable {
    private let client: APIClient
    private let sourceName = "AWC METAR"

    public init(client: APIClient = .shared) {
        self.client = client
    }

    public func fetchMETARs(stationIDs: [String]) async throws -> [METARObservation] {
        guard !stationIDs.isEmpty else { return [] }
        let joined = stationIDs.map { $0.uppercased() }.joined(separator: ",")
        var components = URLComponents(string: "https://aviationweather.gov/api/data/metar")!
        components.queryItems = [
            URLQueryItem(name: "ids", value: joined),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components.url else { throw StormScopeError.invalidURL(components.description) }
        let resp = try await client.get(url: url, sourceName: sourceName)
        return parseMETARs(data: resp.data)
    }

    public func parseMETARs(data: Data) -> [METARObservation] {
        guard let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return list.compactMap { item in
            guard let icao = item["icaoId"] as? String else { return nil }
            let obsTime: Date?
            if let epoch = (item["obsTime"] as? NSNumber)?.doubleValue {
                obsTime = Date(timeIntervalSince1970: epoch)
            } else {
                obsTime = StormDateFormatters.parseAPIDate(item["reportTime"] as? String)
            }
            let tempC = (item["temp"] as? NSNumber)?.doubleValue
            let dewC = (item["dewp"] as? NSNumber)?.doubleValue
            let windDir = (item["wdir"] as? NSNumber)?.doubleValue
            let windKt = (item["wspd"] as? NSNumber)?.doubleValue
            let gustKt = (item["wgst"] as? NSNumber)?.doubleValue
            let altimHPa = (item["altim"] as? NSNumber)?.doubleValue
            let rawVis: String?
            let visKm: Double?
            if let s = item["visib"] as? String {
                rawVis = s
                let numeric = Double(s.replacingOccurrences(of: "+", with: "").trimmingCharacters(in: .whitespaces))
                visKm = numeric.map { StormUnitConverter.milesToKm($0) }
            } else if let n = item["visib"] as? NSNumber {
                rawVis = String(format: "%.1f", n.doubleValue)
                visKm = StormUnitConverter.milesToKm(n.doubleValue)
            } else {
                rawVis = nil
                visKm = nil
            }
            let rawOb = (item["rawOb"] as? String) ?? ""

            return METARObservation(
                icaoId: icao,
                stationName: item["name"] as? String,
                obsTime: obsTime,
                tempC: tempC,
                dewPointC: dewC,
                windDirDeg: windDir,
                windSpeedMs: windKt.map { StormUnitConverter.knotsToMs($0) },
                windGustMs: gustKt.map { StormUnitConverter.knotsToMs($0) },
                visibilityKm: visKm,
                visibilityRaw: rawVis,
                altimeterHPa: altimHPa,
                flightCategory: item["fltCat"] as? String,
                weatherString: item["wxString"] as? String,
                rawOb: rawOb,
                latitude: (item["lat"] as? NSNumber)?.doubleValue,
                longitude: (item["lon"] as? NSNumber)?.doubleValue
            )
        }
    }
}
