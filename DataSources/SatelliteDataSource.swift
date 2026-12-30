import Foundation

/// NOAA STAR GOES-19 ABI satellite imagery & animated loop loader with Last-Modified timestamps.
public struct SatelliteDataSource: SatelliteDataSourceProtocol, Sendable {
    private let client: APIClient
    private let cache: CacheManager

    public init(client: APIClient = .shared, cache: CacheManager = .shared) {
        self.client = client
        self.cache = cache
    }

    public func buildURL(sector: SatelliteSector, band: SatelliteBand, animated: Bool) -> URL? {
        if animated, let gifName = sector.animatedGIFName(band: band) {
            return URL(string: "\(StormConstants.goes19BaseURL)/\(sector.pathSegment())/\(band.rawValue)/\(gifName)")
        }
        return URL(string: "\(StormConstants.goes19BaseURL)/\(sector.pathSegment())/\(band.rawValue)/\(sector.stillSizeFilename())")
    }

    public func fetchAsset(sector: SatelliteSector, band: SatelliteBand, animated: Bool) async throws -> SatelliteAsset {
        guard let url = buildURL(sector: sector, band: band, animated: animated) else {
            throw StormScopeError.invalidURL("GOES-19 \(sector.rawValue)/\(band.rawValue)")
        }
        let cacheKey = "sat-\(sector.rawValue)-\(band.rawValue)-\(animated)"

        do {
            let accept = animated ? "image/gif" : "image/jpeg"
            let resp = try await client.get(url: url, sourceName: "NOAA GOES-19", accept: accept)
            let lastMod = StormDateFormatters.parseAPIDate(resp.headerValue("Last-Modified"))
            await cache.storeRawData(resp.data, forKey: cacheKey, sourceName: "NOAA GOES-19", ttl: StormConstants.satelliteCacheTTL)
            return SatelliteAsset(
                sector: sector,
                band: band,
                imageURL: url,
                animated: animated,
                imageData: resp.data,
                lastModified: lastMod,
                freshness: FreshnessMetadata(
                    origin: .live,
                    sourceName: "NOAA GOES-19 ABI",
                    fetchedAt: Date(),
                    validAt: lastMod,
                    staleAfter: StormConstants.satelliteCacheTTL,
                    attribution: "NOAA / NESDIS STAR GOES-19"
                )
            )
        } catch {
            if let cached = await cache.loadRawData(forKey: cacheKey, allowStale: true) {
                return SatelliteAsset(
                    sector: sector,
                    band: band,
                    imageURL: url,
                    animated: animated,
                    imageData: cached.value,
                    lastModified: cached.storedAt,
                    freshness: FreshnessMetadata(
                        origin: .cached,
                        sourceName: cached.sourceName,
                        fetchedAt: cached.storedAt,
                        validAt: cached.storedAt,
                        staleAfter: StormConstants.satelliteCacheTTL,
                        attribution: "NOAA / NESDIS STAR GOES-19 (Cached)"
                    )
                )
            }
            throw error
        }
    }
}
