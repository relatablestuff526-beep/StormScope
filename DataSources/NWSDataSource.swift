import Foundation

/// National Weather Service public API integration (`api.weather.gov`).
/// Zero API keys required; requires descriptive User-Agent header.
public struct NWSDataSource: NWSAlertDataSourceProtocol, ForecastDiscussionDataSourceProtocol, Sendable {
    private let client: APIClient
    private let sourceName = "NWS API"

    public init(client: APIClient = .shared) {
        self.client = client
    }

    // MARK: - Points & Metadata

    public func fetchPointMetadata(latitude: Double, longitude: Double) async throws -> NWSPointMetadata {
        let latStr = String(format: "%.4f", latitude)
        let lonStr = String(format: "%.4f", longitude)
        guard let url = URL(string: "https://api.weather.gov/points/\(latStr),\(lonStr)") else {
            throw StormScopeError.invalidURL("points/\(latStr),\(lonStr)")
        }
        let resp = try await client.get(url: url, sourceName: sourceName, accept: "application/geo+json")
        guard let json = try JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
              let props = json["properties"] as? [String: Any],
              let cwa = props["cwa"] as? String,
              let gridId = props["gridId"] as? String,
              let gridX = props["gridX"] as? Int,
              let gridY = props["gridY"] as? Int,
              let forecastStr = props["forecast"] as? String,
              let hourlyStr = props["forecastHourly"] as? String,
              let stationsStr = props["observationStations"] as? String,
              let forecastURL = URL(string: forecastStr),
              let hourlyURL = URL(string: hourlyStr),
              let stationsURL = URL(string: stationsStr) else {
            throw StormScopeError.decodingFailed(source: sourceName, detail: "Invalid /points payload")
        }
        return NWSPointMetadata(
            cwa: cwa,
            gridId: gridId,
            gridX: gridX,
            gridY: gridY,
            forecastURL: forecastURL,
            forecastHourlyURL: hourlyURL,
            observationStationsURL: stationsURL,
            countyZoneURL: props["county"] as? String,
            forecastZoneURL: props["forecastZone"] as? String,
            radarStation: props["radarStation"] as? String
        )
    }

    // MARK: - Latest Station Observation

    public func fetchLatestObservation(stationsURL: URL) async throws -> CurrentConditions {
        let stResp = try await client.get(url: stationsURL, sourceName: sourceName, accept: "application/geo+json")
        guard let stJSON = try JSONSerialization.jsonObject(with: stResp.data) as? [String: Any],
              let features = stJSON["features"] as? [[String: Any]] else {
            throw StormScopeError.decodingFailed(source: sourceName, detail: "Invalid stations list")
        }
        // Try up to first 3 nearest stations in case the closest lacks recent telemetry
        for feature in features.prefix(3) {
            guard let props = feature["properties"] as? [String: Any],
                  let stationID = props["stationIdentifier"] as? String,
                  let obsURL = URL(string: "https://api.weather.gov/stations/\(stationID)/observations/latest") else {
                continue
            }
            guard let obsResp = try? await client.get(url: obsURL, sourceName: sourceName, accept: "application/geo+json"),
                  let obs = parseObservation(data: obsResp.data, stationID: stationID) else {
                continue
            }
            if obs.temperatureC != nil {
                return obs
            }
        }
        throw StormScopeError.emptyResponse(source: sourceName)
    }

    public func parseObservation(data: Data, stationID: String) -> CurrentConditions? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let props = json["properties"] as? [String: Any] else {
            return nil
        }

        let tempC = extractQuantitativeValue(props["temperature"], target: .tempC)
        let dewC = extractQuantitativeValue(props["dewpoint"], target: .tempC)
        let windMs = extractQuantitativeValue(props["windSpeed"], target: .speedMs)
        let gustMs = extractQuantitativeValue(props["windGust"], target: .speedMs)
        let windDir = extractQuantitativeValue(props["windDirection"], target: .raw)
        let baroHPa = extractQuantitativeValue(props["barometricPressure"], target: .pressureHPa)
        let slpHPa = extractQuantitativeValue(props["seaLevelPressure"], target: .pressureHPa)
        let visKm = extractQuantitativeValue(props["visibility"], target: .distanceKm)
        let rh = extractQuantitativeValue(props["relativeHumidity"], target: .raw)
        let windChillC = extractQuantitativeValue(props["windChill"], target: .tempC)
        let heatIndexC = extractQuantitativeValue(props["heatIndex"], target: .tempC)
        let precipMm = extractQuantitativeValue(props["precipitationLastHour"], target: .precipMm)

        let textDesc = (props["textDescription"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let obsDate = StormDateFormatters.parseAPIDate(props["timestamp"] as? String)
        let derivedFeelsLike: Double?
        if let wc = windChillC { derivedFeelsLike = wc }
        else if let hi = heatIndexC { derivedFeelsLike = hi }
        else if let t = tempC, let h = rh, let w = windMs {
            derivedFeelsLike = MeteorologyCalculations.feelsLikeCelsius(tempC: t, relativeHumidity: h, windSpeedMs: w)
        } else {
            derivedFeelsLike = tempC
        }

        return CurrentConditions(
            temperatureC: tempC,
            feelsLikeC: derivedFeelsLike,
            condition: WeatherConditionCode.fromNWSText(textDesc),
            conditionText: textDesc?.isEmpty == false ? textDesc! : "Observed",
            humidityPercent: rh,
            dewPointC: dewC,
            windSpeedMs: windMs,
            windDirectionDeg: windDir,
            windGustMs: gustMs,
            pressureHPa: slpHPa ?? baroHPa,
            visibilityKm: visKm,
            precipitationLastHourMm: precipMm,
            stationID: stationID,
            observationTime: obsDate,
            rawSourceLabel: "NWS \(stationID)"
        )
    }

    // MARK: - NWS Hourly & 7-Day Forecast

    public func fetchHourlyForecast(url: URL) async throws -> [HourlyForecastPoint] {
        let resp = try await client.get(url: url, sourceName: sourceName, accept: "application/geo+json")
        return parseHourlyForecast(data: resp.data)
    }

    public func parseHourlyForecast(data: Data) -> [HourlyForecastPoint] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let props = json["properties"] as? [String: Any],
              let periods = props["periods"] as? [[String: Any]] else {
            return []
        }
        return periods.compactMap { p in
            guard let start = StormDateFormatters.parseAPIDate(p["startTime"] as? String) else { return nil }
            let tempVal = (p["temperature"] as? NSNumber)?.doubleValue
            let unit = (p["temperatureUnit"] as? String) ?? "F"
            let tempC = tempVal.map { unit.uppercased() == "C" ? $0 : StormUnitConverter.fahrenheitToCelsius($0) }
            let dewC = extractQuantitativeValue(p["dewpoint"], target: .tempC)
            let rh = extractQuantitativeValue(p["relativeHumidity"], target: .raw)
            let pop = extractQuantitativeValue(p["probabilityOfPrecipitation"], target: .raw)
            let windMs = parseNWSWindSpeedString(p["windSpeed"] as? String)
            let windDir = StormUnitConverter.degrees(fromCardinal: p["windDirection"] as? String)
            let shortText = (p["shortForecast"] as? String) ?? ""
            let isDay = (p["isDaytime"] as? Bool) ?? true

            return HourlyForecastPoint(
                time: start,
                temperatureC: tempC,
                dewPointC: dewC,
                humidityPercent: rh,
                precipitationProbabilityPercent: pop,
                windSpeedMs: windMs,
                windDirectionDeg: windDir,
                condition: WeatherConditionCode.fromNWSText(shortText),
                conditionText: shortText,
                isDaytime: isDay,
                source: "NWS"
            )
        }
    }

    public func fetchDetailedForecastPeriods(url: URL) async throws -> [DailyForecastPoint] {
        let resp = try await client.get(url: url, sourceName: sourceName, accept: "application/geo+json")
        guard let json = try JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
              let props = json["properties"] as? [String: Any],
              let periods = props["periods"] as? [[String: Any]] else {
            return []
        }
        return periods.compactMap { p in
            guard let start = StormDateFormatters.parseAPIDate(p["startTime"] as? String) else { return nil }
            let name = (p["name"] as? String) ?? ""
            let isDay = (p["isDaytime"] as? Bool) ?? true
            let tempVal = (p["temperature"] as? NSNumber)?.doubleValue
            let unit = (p["temperatureUnit"] as? String) ?? "F"
            let tempC = tempVal.map { unit.uppercased() == "C" ? $0 : StormUnitConverter.fahrenheitToCelsius($0) }
            let pop = extractQuantitativeValue(p["probabilityOfPrecipitation"], target: .raw)
            let windMs = parseNWSWindSpeedString(p["windSpeed"] as? String)
            let windDir = StormUnitConverter.degrees(fromCardinal: p["windDirection"] as? String)
            let shortText = (p["shortForecast"] as? String) ?? name
            let detailed = (p["detailedForecast"] as? String)

            return DailyForecastPoint(
                date: start,
                tempMaxC: isDay ? tempC : nil,
                tempMinC: isDay ? nil : tempC,
                condition: WeatherConditionCode.fromNWSText(shortText),
                conditionText: name.isEmpty ? shortText : "\(name): \(shortText)",
                detailedSummary: detailed,
                precipitationProbabilityMaxPercent: pop,
                windSpeedMaxMs: windMs,
                windDirectionDominantDeg: windDir,
                source: "NWS"
            )
        }
    }

    // MARK: - Active Official Alerts

    public func fetchActiveAlerts(area: String? = nil, point: (Double, Double)? = nil) async throws -> [WeatherAlert] {
        var components = URLComponents(string: "https://api.weather.gov/alerts/active")!
        var items = [URLQueryItem(name: "status", value: "actual")]
        if let point {
            items.append(URLQueryItem(name: "point", value: String(format: "%.4f,%.4f", point.0, point.1)))
        } else if let area, !area.isEmpty {
            items.append(URLQueryItem(name: "area", value: area.uppercased()))
        }
        components.queryItems = items
        guard let url = components.url else {
            throw StormScopeError.invalidURL(components.description)
        }
        let resp = try await client.get(url: url, sourceName: sourceName, accept: "application/geo+json")
        return try parseAlerts(data: resp.data)
    }

    public func parseAlerts(data: Data) throws -> [WeatherAlert] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let features = json["features"] as? [[String: Any]] else {
            throw StormScopeError.decodingFailed(source: sourceName, detail: "Invalid GeoJSON alerts")
        }
        return features.compactMap { feature in
            guard let props = feature["properties"] as? [String: Any],
                  let id = (props["id"] as? String) ?? (feature["id"] as? String),
                  let event = props["event"] as? String else {
                return nil
            }
            let geocode = props["geocode"] as? [String: Any]
            let same = geocode?["SAME"] as? [String] ?? []
            let ugc = geocode?["UGC"] as? [String] ?? []
            let polygons = extractPolygons(from: feature["geometry"] as? [String: Any], idPrefix: id)

            return WeatherAlert(
                id: id,
                event: event,
                category: AlertCategory.classify(event: event),
                severity: AlertSeverity.from(props["severity"] as? String),
                urgency: (props["urgency"] as? String) ?? "Unknown",
                certainty: (props["certainty"] as? String) ?? "Unknown",
                status: (props["status"] as? String) ?? "Actual",
                messageType: (props["messageType"] as? String) ?? "Alert",
                senderName: (props["senderName"] as? String) ?? "National Weather Service",
                areaDesc: (props["areaDesc"] as? String) ?? "Unspecified area",
                affectedZones: props["affectedZones"] as? [String] ?? [],
                sameCodes: same,
                ugcCodes: ugc,
                sent: StormDateFormatters.parseAPIDate(props["sent"] as? String),
                effective: StormDateFormatters.parseAPIDate(props["effective"] as? String),
                onset: StormDateFormatters.parseAPIDate(props["onset"] as? String),
                expires: StormDateFormatters.parseAPIDate(props["expires"] as? String),
                ends: StormDateFormatters.parseAPIDate(props["ends"] as? String),
                headline: props["headline"] as? String,
                descriptionText: (props["description"] as? String) ?? "No description provided.",
                instruction: props["instruction"] as? String,
                response: props["response"] as? String,
                webURL: (props["web"] as? String).flatMap(URL.init(string:)),
                polygons: polygons
            )
        }
        .sorted { lhs, rhs in
            if lhs.severity != rhs.severity { return lhs.severity > rhs.severity }
            return (lhs.sent ?? .distantPast) > (rhs.sent ?? .distantPast)
        }
    }

    public func fetchCountyGeometry(zoneID: String) async throws -> [AlertPolygon] {
        guard let url = URL(string: "https://api.weather.gov/zones/county/\(zoneID)") else {
            throw StormScopeError.invalidURL(zoneID)
        }
        let resp = try await client.get(url: url, sourceName: sourceName, accept: "application/geo+json")
        guard let json = try JSONSerialization.jsonObject(with: resp.data) as? [String: Any] else {
            return []
        }
        return extractPolygons(from: json["geometry"] as? [String: Any], idPrefix: zoneID)
    }

    // MARK: - Area Forecast Discussion (AFD)

    public func fetchLatestAFD(officeCode: String) async throws -> ForecastDiscussion {
        let code = officeCode.uppercased()
        guard let listURL = URL(string: "https://api.weather.gov/products/types/AFD/locations/\(code)") else {
            throw StormScopeError.invalidURL("AFD/\(code)")
        }
        let listResp = try await client.get(url: listURL, sourceName: sourceName, accept: "application/ld+json")
        guard let listJSON = try JSONSerialization.jsonObject(with: listResp.data) as? [String: Any],
              let graph = listJSON["@graph"] as? [[String: Any]],
              let first = graph.first,
              let idString = first["@id"] as? String,
              let productURL = URL(string: idString) else {
            throw StormScopeError.emptyResponse(source: "\(sourceName) AFD")
        }
        let prodResp = try await client.get(url: productURL, sourceName: sourceName, accept: "application/ld+json")
        guard let prodJSON = try JSONSerialization.jsonObject(with: prodResp.data) as? [String: Any],
              let text = prodJSON["productText"] as? String else {
            throw StormScopeError.decodingFailed(source: sourceName, detail: "Missing AFD productText")
        }
        let issued = StormDateFormatters.parseAPIDate(prodJSON["issuanceTime"] as? String)
        return ForecastDiscussion(
            id: (prodJSON["id"] as? String) ?? idString,
            issuingOffice: (prodJSON["issuingOffice"] as? String) ?? code,
            wmoCollectiveID: prodJSON["wmoCollectiveId"] as? String,
            issuanceTime: issued,
            productName: (prodJSON["productName"] as? String) ?? "Area Forecast Discussion",
            productText: text,
            freshness: FreshnessMetadata(
                origin: .live,
                sourceName: "NWS \(code) AFD",
                fetchedAt: Date(),
                validAt: issued,
                staleAfter: StormConstants.afdCacheTTL,
                attribution: "National Weather Service / NOAA"
            )
        )
    }

    // MARK: - Radar Station Info

    public func fetchRadarStation(stationID: String) async throws -> RadarStationInfo {
        guard let url = URL(string: "https://api.weather.gov/radar/stations/\(stationID.uppercased())") else {
            throw StormScopeError.invalidURL(stationID)
        }
        let resp = try await client.get(url: url, sourceName: sourceName, accept: "application/geo+json")
        guard let json = try JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
              let props = json["properties"] as? [String: Any],
              let geom = json["geometry"] as? [String: Any],
              let coords = geom["coordinates"] as? [Double], coords.count >= 2 else {
            throw StormScopeError.decodingFailed(source: sourceName, detail: "Invalid radar station payload")
        }
        let elev = extractQuantitativeValue(props["elevation"], target: .raw)
        return RadarStationInfo(
            id: (props["id"] as? String) ?? stationID.uppercased(),
            name: (props["name"] as? String) ?? stationID.uppercased(),
            latitude: coords[1],
            longitude: coords[0],
            elevationMeters: elev
        )
    }

    // MARK: - Helpers

    private enum QuantitativeTarget {
        case tempC, speedMs, pressureHPa, distanceKm, precipMm, raw
    }

    private func extractQuantitativeValue(_ obj: Any?, target: QuantitativeTarget) -> Double? {
        guard let dict = obj as? [String: Any],
              let num = dict["value"] as? NSNumber else {
            return nil
        }
        let v = num.doubleValue
        let unit = (dict["unitCode"] as? String) ?? ""
        switch target {
        case .tempC:
            if unit.contains("degF") { return StormUnitConverter.fahrenheitToCelsius(v) }
            if unit.contains("K") { return StormUnitConverter.kelvinToCelsius(v) }
            return v
        case .speedMs:
            if unit.contains("km_h") { return StormUnitConverter.kmhToMs(v) }
            if unit.contains("mi_h") || unit.contains("mph") { return StormUnitConverter.mphToMs(v) }
            if unit.contains("kt") || unit.contains("kn") { return StormUnitConverter.knotsToMs(v) }
            return v
        case .pressureHPa:
            if unit.contains(":Pa") { return StormUnitConverter.paToHPa(v) }
            if unit.contains("inHg") { return StormUnitConverter.inHgToHPa(v) }
            return v
        case .distanceKm:
            if unit.contains(":m") { return v / 1000.0 }
            if unit.contains("mi") { return StormUnitConverter.milesToKm(v) }
            return v
        case .precipMm:
            if unit.contains(":m") && !unit.contains("mm") { return v * 1000.0 }
            if unit.contains("in") { return StormUnitConverter.inchesToMm(v) }
            return v
        case .raw:
            return v
        }
    }

    private func parseNWSWindSpeedString(_ raw: String?) -> Double? {
        guard let raw else { return nil }
        let nums = raw.split { !$0.isNumber && $0 != "." }.compactMap { Double($0) }
        guard !nums.isEmpty else { return nil }
        let avg = nums.reduce(0, +) / Double(nums.count)
        if raw.lowercased().contains("km") { return StormUnitConverter.kmhToMs(avg) }
        if raw.lowercased().contains("kt") { return StormUnitConverter.knotsToMs(avg) }
        return StormUnitConverter.mphToMs(avg)
    }

    private func extractPolygons(from geometry: [String: Any]?, idPrefix: String) -> [AlertPolygon] {
        guard let geometry, let type = geometry["type"] as? String else { return [] }
        var result: [AlertPolygon] = []

        if type == "Polygon", let rings = geometry["coordinates"] as? [[[Double]]], let outer = rings.first {
            let coords = outer.compactMap { pair -> AlertCoordinate? in
                guard pair.count >= 2 else { return nil }
                return AlertCoordinate(latitude: pair[1], longitude: pair[0])
            }
            if coords.count >= 3 {
                result.append(AlertPolygon(id: "\(idPrefix)-0", coordinates: coords))
            }
        } else if type == "MultiPolygon", let polys = geometry["coordinates"] as? [[[[Double]]]] {
            for (idx, rings) in polys.enumerated() {
                if let outer = rings.first {
                    let coords = outer.compactMap { pair -> AlertCoordinate? in
                        guard pair.count >= 2 else { return nil }
                        return AlertCoordinate(latitude: pair[1], longitude: pair[0])
                    }
                    if coords.count >= 3 {
                        result.append(AlertPolygon(id: "\(idPrefix)-\(idx)", coordinates: coords))
                    }
                }
            }
        }
        return result
    }
}
