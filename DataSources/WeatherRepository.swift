import Foundation

/// Repository orchestrating NWS primary (US), Open-Meteo enriched/global data, AWC METAR,
/// multi-model comparisons, upper-air soundings, and dual-tier caching with offline fallback.
public actor WeatherRepository {
    public static let shared = WeatherRepository()

    private let nws = NWSDataSource()
    private let openMeteo = OpenMeteoDataSource()
    private let aviation = AviationWeatherDataSource()
    private let radar = RadarDataSource()
    private let satellite = SatelliteDataSource()
    private let cache: CacheManager

    public init(cache: CacheManager = .shared) {
        self.cache = cache
    }

    public func loadWeatherBundle(for location: WeatherLocation, forceRefresh: Bool = false) async throws -> WeatherBundle {
        let key = "weather-bundle-\(location.id)"
        if !forceRefresh, let hit = await cache.load(WeatherBundle.self, forKey: key, allowStale: false) {
            return WeatherBundle(
                locationID: hit.value.locationID,
                timeZoneIdentifier: hit.value.timeZoneIdentifier,
                current: hit.value.current,
                hourly: hit.value.hourly,
                nwsHourly: hit.value.nwsHourly,
                daily: hit.value.daily,
                nwsDetailedPeriods: hit.value.nwsDetailedPeriods,
                recentHistory: hit.value.recentHistory,
                airQuality: hit.value.airQuality,
                metar: hit.value.metar,
                nwsMeta: hit.value.nwsMeta,
                freshness: FreshnessMetadata(
                    origin: .cached,
                    sourceName: hit.value.freshness.sourceName,
                    fetchedAt: hit.storedAt,
                    validAt: hit.value.freshness.validAt,
                    staleAfter: StormConstants.currentWeatherCacheTTL,
                    attribution: hit.value.freshness.attribution
                ),
                sourceNotes: hit.value.sourceNotes
            )
        }

        // Fetch Open-Meteo, AQ, and NWS in parallel; survive individual failures gracefully
        async let omTask = try? openMeteo.fetchForecast(latitude: location.latitude, longitude: location.longitude)
        async let aqTask = try? openMeteo.fetchAirQuality(latitude: location.latitude, longitude: location.longitude)
        async let nwsMetaTask = try? nws.fetchPointMetadata(latitude: location.latitude, longitude: location.longitude)

        let om = await omTask
        let aq = await aqTask
        let nwsMeta = await nwsMetaTask

        var nwsObs: CurrentConditions?
        var nwsHourly: [HourlyForecastPoint] = []
        var nwsDetailed: [DailyForecastPoint] = []
        var metarObs: METARObservation?
        var notes: [String] = []

        if let meta = nwsMeta {
            async let obsTask = try? nws.fetchLatestObservation(stationsURL: meta.observationStationsURL)
            async let hTask = try? nws.fetchHourlyForecast(url: meta.forecastHourlyURL)
            async let dTask = try? nws.fetchDetailedForecastPeriods(url: meta.forecastURL)
            nwsObs = await obsTask
            nwsHourly = (await hTask) ?? []
            nwsDetailed = (await dTask) ?? []

            let stationCandidate = nwsObs?.stationID ?? (location.nwsOffice == "DTX" ? "KDTW" : nil)
            if let st = stationCandidate {
                metarObs = try? await aviation.fetchMETARs(stationIDs: [st]).first
            }
            notes.append("NWS Office: \(meta.cwa) · Grid \(meta.gridId) \(meta.gridX),\(meta.gridY)")
        } else {
            notes.append("NWS endpoint unavailable (non-US coordinate or outage).")
        }

        // If neither primary source returned data, return stale cache or throw
        guard om != nil || nwsObs != nil else {
            if let stale = await cache.load(WeatherBundle.self, forKey: key, allowStale: true) {
                var staleNotes = stale.value.sourceNotes
                staleNotes.insert("Offline / upstream failure — displaying last cached snapshot.", at: 0)
                return WeatherBundle(
                    locationID: stale.value.locationID,
                    timeZoneIdentifier: stale.value.timeZoneIdentifier,
                    current: stale.value.current,
                    hourly: stale.value.hourly,
                    nwsHourly: stale.value.nwsHourly,
                    daily: stale.value.daily,
                    nwsDetailedPeriods: stale.value.nwsDetailedPeriods,
                    recentHistory: stale.value.recentHistory,
                    airQuality: stale.value.airQuality,
                    metar: stale.value.metar,
                    nwsMeta: stale.value.nwsMeta,
                    freshness: FreshnessMetadata(
                        origin: .cached,
                        sourceName: stale.sourceName,
                        fetchedAt: stale.storedAt,
                        validAt: stale.value.freshness.validAt,
                        staleAfter: StormConstants.currentWeatherCacheTTL,
                        attribution: stale.value.freshness.attribution
                    ),
                    sourceNotes: staleNotes
                )
            }
            throw StormScopeError.offline
        }

        // Merge best available fields without fabricating missing numbers
        let baseCur = om?.current ?? CurrentConditions()
        let mergedCurrent = CurrentConditions(
            temperatureC: nwsObs?.temperatureC ?? baseCur.temperatureC ?? metarObs?.tempC,
            feelsLikeC: nwsObs?.feelsLikeC ?? baseCur.feelsLikeC,
            condition: (nwsObs?.condition != .unknown && nwsObs?.condition != nil) ? nwsObs!.condition : baseCur.condition,
            conditionText: (nwsObs?.conditionText.isEmpty == false && nwsObs?.conditionText != "Observed") ? nwsObs!.conditionText : baseCur.conditionText,
            humidityPercent: nwsObs?.humidityPercent ?? baseCur.humidityPercent,
            dewPointC: nwsObs?.dewPointC ?? baseCur.dewPointC ?? metarObs?.dewPointC,
            windSpeedMs: nwsObs?.windSpeedMs ?? baseCur.windSpeedMs ?? metarObs?.windSpeedMs,
            windDirectionDeg: nwsObs?.windDirectionDeg ?? baseCur.windDirectionDeg ?? metarObs?.windDirDeg,
            windGustMs: nwsObs?.windGustMs ?? baseCur.windGustMs ?? metarObs?.windGustMs,
            pressureHPa: nwsObs?.pressureHPa ?? baseCur.pressureHPa ?? metarObs?.altimeterHPa,
            pressureTrendHPa3h: baseCur.pressureTrendHPa3h,
            visibilityKm: nwsObs?.visibilityKm ?? baseCur.visibilityKm ?? metarObs?.visibilityKm,
            cloudCoverPercent: baseCur.cloudCoverPercent,
            uvIndex: aq?.uvIndex ?? baseCur.uvIndex,
            precipitationLastHourMm: nwsObs?.precipitationLastHourMm ?? baseCur.precipitationLastHourMm,
            precipitationProbabilityPercent: nwsHourly.first?.precipitationProbabilityPercent ?? baseCur.precipitationProbabilityPercent,
            isDaytime: baseCur.isDaytime,
            stationID: nwsObs?.stationID ?? metarObs?.icaoId,
            observationTime: nwsObs?.observationTime ?? baseCur.observationTime,
            rawSourceLabel: [nwsObs?.rawSourceLabel, om != nil ? "Open-Meteo" : nil, metarObs.map { "METAR \($0.icaoId)" }]
                .compactMap { $0 }
                .joined(separator: " + ")
        )

        let sourceTitle = nwsObs != nil ? "NWS + Open-Meteo" : "Open-Meteo"
        if om != nil { notes.append("Open-Meteo SI forecast & 48h history loaded.") }
        if aq != nil { notes.append("Open-Meteo Air Quality loaded.") }
        if let m = metarObs { notes.append("AWC METAR \(m.icaoId) (\(m.flightCategory ?? "N/A")) loaded.") }

        let bundle = WeatherBundle(
            locationID: location.id,
            timeZoneIdentifier: om?.timeZoneIdentifier ?? TimeZone.current.identifier,
            current: mergedCurrent,
            hourly: om?.hourly ?? [],
            nwsHourly: nwsHourly,
            daily: om?.daily ?? [],
            nwsDetailedPeriods: nwsDetailed,
            recentHistory: om?.recentHistory ?? [],
            airQuality: aq,
            metar: metarObs,
            nwsMeta: nwsMeta,
            freshness: FreshnessMetadata(
                origin: .live,
                sourceName: sourceTitle,
                fetchedAt: Date(),
                validAt: mergedCurrent.observationTime,
                staleAfter: StormConstants.currentWeatherCacheTTL,
                attribution: "NWS/NOAA · Open-Meteo · Aviation Weather Center"
            ),
            sourceNotes: notes
        )
        await cache.store(bundle, forKey: key, sourceName: sourceTitle, ttl: StormConstants.currentWeatherCacheTTL)
        return bundle
    }

    public func loadAlerts(area: String? = "MI", point: (Double, Double)? = nil, forceRefresh: Bool = false) async throws -> (alerts: [WeatherAlert], freshness: FreshnessMetadata) {
        let key = point != nil ? "alerts-pt-\(String(format: "%.2f_%.2f", point!.0, point!.1))" : "alerts-area-\(area ?? "US")"
        if !forceRefresh, let hit = await cache.load([WeatherAlert].self, forKey: key, allowStale: false) {
            return (hit.value, FreshnessMetadata(origin: .cached, sourceName: "NWS Alerts", fetchedAt: hit.storedAt, staleAfter: StormConstants.alertsCacheTTL, attribution: "National Weather Service CAP"))
        }
        do {
            let alerts = try await nws.fetchActiveAlerts(area: area, point: point)
            await cache.store(alerts, forKey: key, sourceName: "NWS Alerts", ttl: StormConstants.alertsCacheTTL)
            return (alerts, FreshnessMetadata(origin: .live, sourceName: "NWS Alerts API", fetchedAt: Date(), staleAfter: StormConstants.alertsCacheTTL, attribution: "National Weather Service CAP"))
        } catch {
            if let stale = await cache.load([WeatherAlert].self, forKey: key, allowStale: true) {
                return (stale.value, FreshnessMetadata(origin: .cached, sourceName: "NWS Alerts (Cached)", fetchedAt: stale.storedAt, staleAfter: StormConstants.alertsCacheTTL, attribution: "National Weather Service CAP"))
            }
            throw error
        }
    }

    public func loadModelComparison(for location: WeatherLocation, forceRefresh: Bool = false) async throws -> ForecastComparisonBundle {
        let key = "models-\(location.id)"
        if !forceRefresh, let hit = await cache.load(ForecastComparisonBundle.self, forKey: key, allowStale: false) {
            return ForecastComparisonBundle(
                locationID: hit.value.locationID,
                points: hit.value.points,
                freshness: FreshnessMetadata(origin: .cached, sourceName: hit.value.freshness.sourceName, fetchedAt: hit.storedAt, staleAfter: StormConstants.modelComparisonCacheTTL, attribution: hit.value.freshness.attribution),
                availableModels: hit.value.availableModels
            )
        }
        do {
            let bundle = try await openMeteo.fetchModelComparison(location: location)
            await cache.store(bundle, forKey: key, sourceName: "Open-Meteo Multi-Model", ttl: StormConstants.modelComparisonCacheTTL)
            return bundle
        } catch {
            if let stale = await cache.load(ForecastComparisonBundle.self, forKey: key, allowStale: true) {
                return ForecastComparisonBundle(
                    locationID: stale.value.locationID,
                    points: stale.value.points,
                    freshness: FreshnessMetadata(origin: .cached, sourceName: stale.sourceName, fetchedAt: stale.storedAt, staleAfter: StormConstants.modelComparisonCacheTTL, attribution: stale.value.freshness.attribution),
                    availableModels: stale.value.availableModels
                )
            }
            throw error
        }
    }

    public func loadAFD(officeCode: String, forceRefresh: Bool = false) async throws -> ForecastDiscussion {
        let key = "afd-\(officeCode.uppercased())"
        if !forceRefresh, let hit = await cache.load(ForecastDiscussion.self, forKey: key, allowStale: false) {
            return ForecastDiscussion(
                id: hit.value.id,
                issuingOffice: hit.value.issuingOffice,
                wmoCollectiveID: hit.value.wmoCollectiveID,
                issuanceTime: hit.value.issuanceTime,
                productName: hit.value.productName,
                productText: hit.value.productText,
                freshness: FreshnessMetadata(origin: .cached, sourceName: "NWS \(officeCode.uppercased()) AFD", fetchedAt: hit.storedAt, validAt: hit.value.issuanceTime, staleAfter: StormConstants.afdCacheTTL)
            )
        }
        do {
            let afd = try await nws.fetchLatestAFD(officeCode: officeCode)
            await cache.store(afd, forKey: key, sourceName: "NWS \(officeCode.uppercased()) AFD", ttl: StormConstants.afdCacheTTL)
            return afd
        } catch {
            if let stale = await cache.load(ForecastDiscussion.self, forKey: key, allowStale: true) {
                return ForecastDiscussion(
                    id: stale.value.id,
                    issuingOffice: stale.value.issuingOffice,
                    wmoCollectiveID: stale.value.wmoCollectiveID,
                    issuanceTime: stale.value.issuanceTime,
                    productName: stale.value.productName,
                    productText: stale.value.productText,
                    freshness: FreshnessMetadata(origin: .cached, sourceName: stale.sourceName, fetchedAt: stale.storedAt, validAt: stale.value.issuanceTime, staleAfter: StormConstants.afdCacheTTL)
                )
            }
            throw error
        }
    }

    public func loadUpperAir(for location: WeatherLocation, forceRefresh: Bool = false) async throws -> AtmosphericAnalysisBundle {
        let key = "upper-air-\(location.id)"
        if !forceRefresh, let hit = await cache.load(AtmosphericAnalysisBundle.self, forKey: key, allowStale: false) {
            return AtmosphericAnalysisBundle(
                locationID: hit.value.locationID,
                hours: hit.value.hours,
                freshness: FreshnessMetadata(origin: .cached, sourceName: hit.value.freshness.sourceName, fetchedAt: hit.storedAt, staleAfter: StormConstants.forecastCacheTTL, attribution: hit.value.freshness.attribution)
            )
        }
        do {
            let bundle = try await openMeteo.fetchUpperAir(location: location)
            await cache.store(bundle, forKey: key, sourceName: "Open-Meteo Upper Air", ttl: StormConstants.forecastCacheTTL)
            return bundle
        } catch {
            if let stale = await cache.load(AtmosphericAnalysisBundle.self, forKey: key, allowStale: true) {
                return AtmosphericAnalysisBundle(
                    locationID: stale.value.locationID,
                    hours: stale.value.hours,
                    freshness: FreshnessMetadata(origin: .cached, sourceName: stale.sourceName, fetchedAt: stale.storedAt, staleAfter: StormConstants.forecastCacheTTL, attribution: stale.value.freshness.attribution)
                )
            }
            throw error
        }
    }

    public func loadRegionalMETARs(stations: [String] = SoutheastMichiganPresets.regionalStations) async throws -> [METARObservation] {
        let key = "metars-\(stations.joined(separator: "-"))"
        do {
            let list = try await aviation.fetchMETARs(stationIDs: stations)
            await cache.store(list, forKey: key, sourceName: "AWC METAR", ttl: StormConstants.metarCacheTTL)
            return list
        } catch {
            if let stale = await cache.load([METARObservation].self, forKey: key, allowStale: true) {
                return stale.value
            }
            throw error
        }
    }

    public func loadRadarFrames(product: RadarProduct) async throws -> [RadarFrame] {
        try await radar.fetchFrames(for: product)
    }

    public func loadRadarStation(id: String) async throws -> RadarStationInfo {
        try await radar.fetchStationInfo(stationID: id)
    }

    public func loadCountyGeometry(zoneID: String) async throws -> [AlertPolygon] {
        let key = "county-geom-\(zoneID)"
        if let hit = await cache.load([AlertPolygon].self, forKey: key, allowStale: false) {
            return hit.value
        }
        let polys = try await nws.fetchCountyGeometry(zoneID: zoneID)
        if !polys.isEmpty {
            await cache.store(polys, forKey: key, sourceName: "NWS Zones", ttl: 86400 * 7)
        }
        return polys
    }

    public func loadSatellite(sector: SatelliteSector, band: SatelliteBand, animated: Bool) async throws -> SatelliteAsset {
        try await satellite.fetchAsset(sector: sector, band: band, animated: animated)
    }

    public func searchLocations(query: String) async throws -> [GeocodingResult] {
        try await openMeteo.searchLocations(query: query)
    }
}
