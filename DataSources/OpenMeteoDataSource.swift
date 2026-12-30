import Foundation

/// Open-Meteo unauthenticated public endpoints for forecasts, air quality,
/// multi-model comparisons (GFS, ICON, GEM, ECMWF IFS 0.25°), upper-air analysis, and geocoding.
public struct OpenMeteoDataSource: GeocodingDataSourceProtocol, UpperAirDataSourceProtocol, Sendable {
    private let client: APIClient

    public init(client: APIClient = .shared) {
        self.client = client
    }

    public struct ForecastResult: Sendable {
        public let timeZoneIdentifier: String
        public let current: CurrentConditions
        public let hourly: [HourlyForecastPoint]
        public let daily: [DailyForecastPoint]
        public let recentHistory: [HourlyForecastPoint]
    }

    public func fetchForecast(latitude: Double, longitude: Double) async throws -> ForecastResult {
        var components = URLComponents(url: StormConstants.openMeteoForecastURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m"),
            URLQueryItem(name: "hourly", value: "temperature_2m,relative_humidity_2m,dew_point_2m,apparent_temperature,precipitation_probability,precipitation,weather_code,pressure_msl,cloud_cover,visibility,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index,is_day"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_sum,precipitation_probability_max,wind_speed_10m_max,wind_gusts_10m_max,wind_direction_10m_dominant"),
            URLQueryItem(name: "temperature_unit", value: "celsius"),
            URLQueryItem(name: "wind_speed_unit", value: "ms"),
            URLQueryItem(name: "precipitation_unit", value: "mm"),
            URLQueryItem(name: "past_days", value: "2"),
            URLQueryItem(name: "forecast_days", value: "7"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components.url else { throw StormScopeError.invalidURL(components.description) }
        let resp = try await client.get(url: url, sourceName: "Open-Meteo")
        return try parseForecast(data: resp.data)
    }

    public func parseForecast(data: Data) throws -> ForecastResult {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw StormScopeError.decodingFailed(source: "Open-Meteo", detail: "Invalid JSON")
        }
        let tzID = (json["timezone"] as? String) ?? TimeZone.current.identifier
        let currentDict = json["current"] as? [String: Any] ?? [:]
        let currentTime = StormDateFormatters.parseAPIDate(currentDict["time"] as? String, timeZoneIdentifier: tzID) ?? Date()
        let curCode = WeatherConditionCode.fromWMO((currentDict["weather_code"] as? NSNumber)?.intValue)
        let curTemp = (currentDict["temperature_2m"] as? NSNumber)?.doubleValue
        let curRH = (currentDict["relative_humidity_2m"] as? NSNumber)?.doubleValue
        let curDew = (curTemp != nil && curRH != nil) ? MeteorologyCalculations.dewPointCelsius(tempC: curTemp!, relativeHumidity: curRH!) : nil

        // Hourly arrays (includes 2 past days)
        let hDict = json["hourly"] as? [String: Any] ?? [:]
        let hTimes = hDict["time"] as? [String] ?? []
        let hTemp = hDict["temperature_2m"] as? [Any] ?? []
        let hFeels = hDict["apparent_temperature"] as? [Any] ?? []
        let hDew = hDict["dew_point_2m"] as? [Any] ?? []
        let hRH = hDict["relative_humidity_2m"] as? [Any] ?? []
        let hPop = hDict["precipitation_probability"] as? [Any] ?? []
        let hPrecip = hDict["precipitation"] as? [Any] ?? []
        let hCode = hDict["weather_code"] as? [Any] ?? []
        let hPres = hDict["pressure_msl"] as? [Any] ?? []
        let hCloud = hDict["cloud_cover"] as? [Any] ?? []
        let hVis = hDict["visibility"] as? [Any] ?? []
        let hWind = hDict["wind_speed_10m"] as? [Any] ?? []
        let hDir = hDict["wind_direction_10m"] as? [Any] ?? []
        let hGust = hDict["wind_gusts_10m"] as? [Any] ?? []
        let hUV = hDict["uv_index"] as? [Any] ?? []
        let hIsDay = hDict["is_day"] as? [Any] ?? []

        var allHourly: [HourlyForecastPoint] = []
        for idx in hTimes.indices {
            guard let dt = StormDateFormatters.parseAPIDate(hTimes[idx], timeZoneIdentifier: tzID) else { continue }
            let code = WeatherConditionCode.fromWMO(intAt(hCode, idx))
            allHourly.append(HourlyForecastPoint(
                time: dt,
                temperatureC: doubleAt(hTemp, idx),
                feelsLikeC: doubleAt(hFeels, idx),
                dewPointC: doubleAt(hDew, idx),
                humidityPercent: doubleAt(hRH, idx),
                precipitationProbabilityPercent: doubleAt(hPop, idx),
                precipitationMm: doubleAt(hPrecip, idx),
                windSpeedMs: doubleAt(hWind, idx),
                windDirectionDeg: doubleAt(hDir, idx),
                windGustMs: doubleAt(hGust, idx),
                pressureHPa: doubleAt(hPres, idx),
                cloudCoverPercent: doubleAt(hCloud, idx),
                visibilityKm: doubleAt(hVis, idx).map { $0 / 1000.0 },
                uvIndex: doubleAt(hUV, idx),
                condition: code,
                conditionText: code.label,
                isDaytime: (intAt(hIsDay, idx) ?? 1) == 1,
                source: "Open-Meteo"
            ))
        }

        let cutoffPast = currentTime.addingTimeInterval(-3600)
        let recentHistory = allHourly.filter { $0.time <= currentTime }
        let futureHourly = allHourly.filter { $0.time >= cutoffPast }

        // Pressure trend over last 3 hours
        let curPres = (currentDict["pressure_msl"] as? NSNumber)?.doubleValue
        var trend3h: Double? = nil
        if let curPres,
           let past3h = recentHistory.last(where: { $0.time <= currentTime.addingTimeInterval(-10800) })?.pressureHPa {
            trend3h = curPres - past3h
        }

        let curHourPoint = futureHourly.first
        let current = CurrentConditions(
            temperatureC: curTemp,
            feelsLikeC: (currentDict["apparent_temperature"] as? NSNumber)?.doubleValue,
            condition: curCode,
            conditionText: curCode.label,
            humidityPercent: curRH,
            dewPointC: curDew ?? curHourPoint?.dewPointC,
            windSpeedMs: (currentDict["wind_speed_10m"] as? NSNumber)?.doubleValue,
            windDirectionDeg: (currentDict["wind_direction_10m"] as? NSNumber)?.doubleValue,
            windGustMs: (currentDict["wind_gusts_10m"] as? NSNumber)?.doubleValue,
            pressureHPa: curPres,
            pressureTrendHPa3h: trend3h,
            visibilityKm: curHourPoint?.visibilityKm,
            cloudCoverPercent: (currentDict["cloud_cover"] as? NSNumber)?.doubleValue,
            uvIndex: curHourPoint?.uvIndex,
            precipitationLastHourMm: (currentDict["precipitation"] as? NSNumber)?.doubleValue,
            precipitationProbabilityPercent: curHourPoint?.precipitationProbabilityPercent,
            isDaytime: ((currentDict["is_day"] as? NSNumber)?.intValue ?? 1) == 1,
            stationID: nil,
            observationTime: currentTime,
            rawSourceLabel: "Open-Meteo"
        )

        // Daily arrays (skip past_days in daily starting from today)
        let dDict = json["daily"] as? [String: Any] ?? [:]
        let dTimes = dDict["time"] as? [String] ?? []
        let dCode = dDict["weather_code"] as? [Any] ?? []
        let dMax = dDict["temperature_2m_max"] as? [Any] ?? []
        let dMin = dDict["temperature_2m_min"] as? [Any] ?? []
        let dSunrise = dDict["sunrise"] as? [Any] ?? []
        let dSunset = dDict["sunset"] as? [Any] ?? []
        let dUV = dDict["uv_index_max"] as? [Any] ?? []
        let dPrecip = dDict["precipitation_sum"] as? [Any] ?? []
        let dPop = dDict["precipitation_probability_max"] as? [Any] ?? []
        let dWindMax = dDict["wind_speed_10m_max"] as? [Any] ?? []
        let dGustMax = dDict["wind_gusts_10m_max"] as? [Any] ?? []
        let dDirDom = dDict["wind_direction_10m_dominant"] as? [Any] ?? []

        let todayStart = Calendar.current.startOfDay(for: currentTime)
        var daily: [DailyForecastPoint] = []
        for idx in dTimes.indices {
            guard let dt = StormDateFormatters.parseAPIDate(dTimes[idx], timeZoneIdentifier: tzID) else { continue }
            if dt < todayStart.addingTimeInterval(-43200) { continue }
            let code = WeatherConditionCode.fromWMO(intAt(dCode, idx))
            daily.append(DailyForecastPoint(
                date: dt,
                tempMaxC: doubleAt(dMax, idx),
                tempMinC: doubleAt(dMin, idx),
                condition: code,
                conditionText: code.label,
                precipitationProbabilityMaxPercent: doubleAt(dPop, idx),
                precipitationSumMm: doubleAt(dPrecip, idx),
                windSpeedMaxMs: doubleAt(dWindMax, idx),
                windGustMaxMs: doubleAt(dGustMax, idx),
                windDirectionDominantDeg: doubleAt(dDirDom, idx),
                uvIndexMax: doubleAt(dUV, idx),
                sunrise: stringAt(dSunrise, idx).flatMap { StormDateFormatters.parseAPIDate($0, timeZoneIdentifier: tzID) },
                sunset: stringAt(dSunset, idx).flatMap { StormDateFormatters.parseAPIDate($0, timeZoneIdentifier: tzID) },
                source: "Open-Meteo"
            ))
        }

        return ForecastResult(
            timeZoneIdentifier: tzID,
            current: current,
            hourly: futureHourly,
            daily: Array(daily.prefix(7)),
            recentHistory: recentHistory
        )
    }

    // MARK: - Air Quality

    public func fetchAirQuality(latitude: Double, longitude: Double) async throws -> AirQualitySnapshot {
        var components = URLComponents(url: StormConstants.openMeteoAirQualityURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "current", value: "us_aqi,pm10,pm2_5,carbon_monoxide,nitrogen_dioxide,sulphur_dioxide,ozone,uv_index")
        ]
        guard let url = components.url else { throw StormScopeError.invalidURL(components.description) }
        let resp = try await client.get(url: url, sourceName: "Open-Meteo AQ")
        guard let json = try JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
              let c = json["current"] as? [String: Any] else {
            throw StormScopeError.decodingFailed(source: "Open-Meteo AQ", detail: "Missing current AQ block")
        }
        return AirQualitySnapshot(
            usAQI: (c["us_aqi"] as? NSNumber)?.intValue,
            pm25: (c["pm2_5"] as? NSNumber)?.doubleValue,
            pm10: (c["pm10"] as? NSNumber)?.doubleValue,
            ozone: (c["ozone"] as? NSNumber)?.doubleValue,
            no2: (c["nitrogen_dioxide"] as? NSNumber)?.doubleValue,
            so2: (c["sulphur_dioxide"] as? NSNumber)?.doubleValue,
            co: (c["carbon_monoxide"] as? NSNumber)?.doubleValue,
            uvIndex: (c["uv_index"] as? NSNumber)?.doubleValue,
            timestamp: StormDateFormatters.parseAPIDate(c["time"] as? String)
        )
    }

    // MARK: - Multi-Model Forecast Comparison

    public func fetchModelComparison(location: WeatherLocation, forecastDays: Int = 3) async throws -> ForecastComparisonBundle {
        let modelList = ForecastModelType.allCases.map(\.rawValue).joined(separator: ",")
        var components = URLComponents(url: StormConstants.openMeteoForecastURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", location.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", location.longitude)),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation,wind_speed_10m"),
            URLQueryItem(name: "models", value: modelList),
            URLQueryItem(name: "temperature_unit", value: "celsius"),
            URLQueryItem(name: "wind_speed_unit", value: "ms"),
            URLQueryItem(name: "precipitation_unit", value: "mm"),
            URLQueryItem(name: "forecast_days", value: "\(forecastDays)")
        ]
        guard let url = components.url else { throw StormScopeError.invalidURL(components.description) }
        let resp = try await client.get(url: url, sourceName: "Open-Meteo")
        guard let json = try JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
              let hourly = json["hourly"] as? [String: Any],
              let times = hourly["time"] as? [String] else {
            throw StormScopeError.decodingFailed(source: "Open-Meteo", detail: "Missing model comparison block")
        }

        var points: [ModelComparisonPoint] = []
        var available: [ForecastModelType] = []

        for model in ForecastModelType.allCases {
            let tKey = "temperature_2m_\(model.rawValue)"
            let pKey = "precipitation_\(model.rawValue)"
            let wKey = "wind_speed_10m_\(model.rawValue)"
            let tArr = hourly[tKey] as? [Any] ?? []
            let pArr = hourly[pKey] as? [Any] ?? []
            let wArr = hourly[wKey] as? [Any] ?? []

            var hasAny = false
            for idx in times.indices {
                guard let dt = StormDateFormatters.parseAPIDate(times[idx]) else { continue }
                let t = doubleAt(tArr, idx)
                let p = doubleAt(pArr, idx)
                let w = doubleAt(wArr, idx)
                if t != nil || p != nil || w != nil { hasAny = true }
                points.append(ModelComparisonPoint(model: model, time: dt, temperatureC: t, precipitationMm: p, windSpeedMs: w))
            }
            if hasAny { available.append(model) }
        }

        return ForecastComparisonBundle(
            locationID: location.id,
            points: points,
            freshness: FreshnessMetadata(
                origin: .live,
                sourceName: "Open-Meteo Multi-Model",
                fetchedAt: Date(),
                staleAfter: StormConstants.modelComparisonCacheTTL,
                attribution: "NOAA GFS · DWD ICON · ECCC GEM · ECMWF Open Data via Open-Meteo"
            ),
            availableModels: available
        )
    }

    // MARK: - Upper Air / Pressure Levels & Convective Indices

    public func fetchUpperAir(location: WeatherLocation) async throws -> AtmosphericAnalysisBundle {
        var components = URLComponents(url: StormConstants.openMeteoForecastURL, resolvingAgainstBaseURL: false)!
        let vars = [
            "temperature_2m", "dew_point_2m", "wind_speed_10m", "wind_direction_10m", "pressure_msl",
            "temperature_925hPa", "temperature_850hPa", "temperature_700hPa", "temperature_500hPa", "temperature_250hPa",
            "wind_speed_850hPa", "wind_direction_850hPa",
            "wind_speed_500hPa", "wind_direction_500hPa",
            "wind_speed_250hPa", "wind_direction_250hPa",
            "geopotential_height_850hPa", "geopotential_height_700hPa", "geopotential_height_500hPa",
            "cape", "convective_inhibition", "lifted_index", "freezing_level_height"
        ].joined(separator: ",")
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", location.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", location.longitude)),
            URLQueryItem(name: "hourly", value: vars),
            URLQueryItem(name: "temperature_unit", value: "celsius"),
            URLQueryItem(name: "wind_speed_unit", value: "ms"),
            URLQueryItem(name: "forecast_days", value: "2")
        ]
        guard let url = components.url else { throw StormScopeError.invalidURL(components.description) }
        let resp = try await client.get(url: url, sourceName: "Open-Meteo")
        guard let json = try JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
              let h = json["hourly"] as? [String: Any],
              let times = h["time"] as? [String] else {
            throw StormScopeError.decodingFailed(source: "Open-Meteo", detail: "Invalid upper-air payload")
        }

        let arr: (String) -> [Any] = { h[$0] as? [Any] ?? [] }
        let levelsMeta = [925, 850, 700, 500, 250]

        var hours: [UpperAirHour] = []
        for idx in times.indices {
            guard let dt = StormDateFormatters.parseAPIDate(times[idx]) else { continue }
            var levelSamples: [PressureLevelSample] = []
            for p in levelsMeta {
                let sample = PressureLevelSample(
                    pressureHPa: p,
                    temperatureC: doubleAt(arr("temperature_\(p)hPa"), idx),
                    geopotentialHeightM: doubleAt(arr("geopotential_height_\(p)hPa"), idx),
                    windSpeedMs: doubleAt(arr("wind_speed_\(p)hPa"), idx),
                    windDirectionDeg: doubleAt(arr("wind_direction_\(p)hPa"), idx)
                )
                levelSamples.append(sample)
            }
            hours.append(UpperAirHour(
                time: dt,
                surfaceTempC: doubleAt(arr("temperature_2m"), idx),
                surfaceDewPointC: doubleAt(arr("dew_point_2m"), idx),
                surfaceWindSpeedMs: doubleAt(arr("wind_speed_10m"), idx),
                surfaceWindDirDeg: doubleAt(arr("wind_direction_10m"), idx),
                surfacePressureHPa: doubleAt(arr("pressure_msl"), idx),
                capeJkg: doubleAt(arr("cape"), idx),
                cinJkg: doubleAt(arr("convective_inhibition"), idx),
                liftedIndex: doubleAt(arr("lifted_index"), idx),
                freezingLevelM: doubleAt(arr("freezing_level_height"), idx),
                levels: levelSamples
            ))
        }

        return AtmosphericAnalysisBundle(
            locationID: location.id,
            hours: hours,
            freshness: FreshnessMetadata(
                origin: .live,
                sourceName: "Open-Meteo Model Sounding",
                fetchedAt: Date(),
                staleAfter: StormConstants.forecastCacheTTL,
                attribution: "Model-derived upper-air profile via Open-Meteo"
            )
        )
    }

    // MARK: - Geocoding Search

    public func searchLocations(query: String) async throws -> [GeocodingResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        var components = URLComponents(url: StormConstants.openMeteoGeocodingURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "name", value: trimmed),
            URLQueryItem(name: "count", value: "10"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components.url else { throw StormScopeError.invalidURL(components.description) }
        let resp = try await client.get(url: url, sourceName: "Open-Meteo Geo")
        struct GeoResponse: Codable { let results: [GeocodingResult]? }
        let decoded = try JSONDecoder().decode(GeoResponse.self, from: resp.data)
        return decoded.results ?? []
    }

    // MARK: - Helpers

    private func doubleAt(_ arr: [Any], _ idx: Int) -> Double? {
        guard idx < arr.count else { return nil }
        return (arr[idx] as? NSNumber)?.doubleValue
    }

    private func intAt(_ arr: [Any], _ idx: Int) -> Int? {
        guard idx < arr.count else { return nil }
        return (arr[idx] as? NSNumber)?.intValue
    }

    private func stringAt(_ arr: [Any], _ idx: Int) -> String? {
        guard idx < arr.count else { return nil }
        return arr[idx] as? String
    }
}
