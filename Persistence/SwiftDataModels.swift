import Foundation
import SwiftData

@Model
public final class SavedLocationRecord {
    @Attribute(.unique) public var id: String
    public var name: String
    public var subtitle: String
    public var county: String?
    public var stateCode: String
    public var latitude: Double
    public var longitude: Double
    public var nwsOffice: String?
    public var countyZoneID: String?
    public var forecastZoneID: String?
    public var radarStationID: String?
    public var isFavorite: Bool
    public var isDefault: Bool
    public var isCurrentGPS: Bool
    public var sortOrder: Int

    public init(from location: WeatherLocation) {
        self.id = location.id
        self.name = location.name
        self.subtitle = location.subtitle
        self.county = location.county
        self.stateCode = location.stateCode
        self.latitude = location.latitude
        self.longitude = location.longitude
        self.nwsOffice = location.nwsOffice
        self.countyZoneID = location.countyZoneID
        self.forecastZoneID = location.forecastZoneID
        self.radarStationID = location.radarStationID
        self.isFavorite = location.isFavorite
        self.isDefault = location.isDefault
        self.isCurrentGPS = location.isCurrentGPS
        self.sortOrder = location.sortOrder
    }

    public func toDomain() -> WeatherLocation {
        WeatherLocation(
            id: id,
            name: name,
            subtitle: subtitle,
            county: county,
            stateCode: stateCode,
            latitude: latitude,
            longitude: longitude,
            nwsOffice: nwsOffice,
            countyZoneID: countyZoneID,
            forecastZoneID: forecastZoneID,
            radarStationID: radarStationID,
            isFavorite: isFavorite,
            isDefault: isDefault,
            isCurrentGPS: isCurrentGPS,
            sortOrder: sortOrder
        )
    }

    public func update(from location: WeatherLocation) {
        name = location.name
        subtitle = location.subtitle
        county = location.county
        stateCode = location.stateCode
        latitude = location.latitude
        longitude = location.longitude
        nwsOffice = location.nwsOffice
        countyZoneID = location.countyZoneID
        forecastZoneID = location.forecastZoneID
        radarStationID = location.radarStationID
        isFavorite = location.isFavorite
        isDefault = location.isDefault
        isCurrentGPS = location.isCurrentGPS
        sortOrder = location.sortOrder
    }
}

@Model
public final class FieldObservationRecord {
    @Attribute(.unique) public var id: UUID
    public var observedAt: Date
    public var locationName: String
    public var county: String?
    public var latitude: Double?
    public var longitude: Double?
    public var temperatureC: Double?
    public var windSpeedMs: Double?
    public var windGustMs: Double?
    public var windDirectionDeg: Double?
    public var precipitationMm: Double?
    public var visibilityKm: Double?
    public var pressureHPa: Double?
    public var cloudCondition: String
    public var phenomenonRaw: String
    public var notes: String
    @Attribute(.externalStorage) public var photoData: Data?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        observedAt: Date = Date(),
        locationName: String,
        county: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        temperatureC: Double? = nil,
        windSpeedMs: Double? = nil,
        windGustMs: Double? = nil,
        windDirectionDeg: Double? = nil,
        precipitationMm: Double? = nil,
        visibilityKm: Double? = nil,
        pressureHPa: Double? = nil,
        cloudCondition: String = "Partly Cloudy",
        phenomenonRaw: String = SkywarnPhenomenon.clear.rawValue,
        notes: String = "",
        photoData: Data? = nil
    ) {
        self.id = id
        self.observedAt = observedAt
        self.locationName = locationName
        self.county = county
        self.latitude = latitude
        self.longitude = longitude
        self.temperatureC = temperatureC
        self.windSpeedMs = windSpeedMs
        self.windGustMs = windGustMs
        self.windDirectionDeg = windDirectionDeg
        self.precipitationMm = precipitationMm
        self.visibilityKm = visibilityKm
        self.pressureHPa = pressureHPa
        self.cloudCondition = cloudCondition
        self.phenomenonRaw = phenomenonRaw
        self.notes = notes
        self.photoData = photoData
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    public var phenomenon: SkywarnPhenomenon {
        SkywarnPhenomenon(rawValue: phenomenonRaw) ?? .other
    }
}

@Model
public final class StoredWeatherSnapshotRecord {
    @Attribute(.unique) public var id: String
    public var locationID: String
    public var recordedAt: Date
    public var temperatureC: Double?
    public var dewPointC: Double?
    public var humidityPercent: Double?
    public var windSpeedMs: Double?
    public var pressureHPa: Double?
    public var precipitationMm: Double?
    public var conditionText: String
    public var sourceName: String

    public init(
        locationID: String,
        recordedAt: Date,
        temperatureC: Double?,
        dewPointC: Double?,
        humidityPercent: Double?,
        windSpeedMs: Double?,
        pressureHPa: Double?,
        precipitationMm: Double?,
        conditionText: String,
        sourceName: String
    ) {
        // Bucket by 30-min interval so repeated refreshes don't bloat history
        let bucket = Int(recordedAt.timeIntervalSince1970 / 1800)
        self.id = "\(locationID)-\(bucket)"
        self.locationID = locationID
        self.recordedAt = recordedAt
        self.temperatureC = temperatureC
        self.dewPointC = dewPointC
        self.humidityPercent = humidityPercent
        self.windSpeedMs = windSpeedMs
        self.pressureHPa = pressureHPa
        self.precipitationMm = precipitationMm
        self.conditionText = conditionText
        self.sourceName = sourceName
    }
}

@Model
public final class AlertHistoryRecord {
    @Attribute(.unique) public var alertID: String
    public var event: String
    public var severityRaw: String
    public var areaDesc: String
    public var senderName: String
    public var effective: Date?
    public var expires: Date?
    public var descriptionText: String
    public var instruction: String?
    public var payloadJSON: Data?
    public var lastSeenAt: Date
    public var wasExpired: Bool

    public init(from alert: WeatherAlert) {
        self.alertID = alert.id
        self.event = alert.event
        self.severityRaw = alert.severity.rawValue
        self.areaDesc = alert.areaDesc
        self.senderName = alert.senderName
        self.effective = alert.effective
        self.expires = alert.ends ?? alert.expires
        self.descriptionText = alert.descriptionText
        self.instruction = alert.instruction
        self.payloadJSON = try? JSONEncoder().encode(alert)
        self.lastSeenAt = Date()
        self.wasExpired = alert.isExpired
    }

    public func toAlert() -> WeatherAlert? {
        guard let data = payloadJSON else { return nil }
        return try? JSONDecoder().decode(WeatherAlert.self, from: data)
    }
}

@Model
public final class CachedPayloadRecord {
    @Attribute(.unique) public var cacheKey: String
    public var sourceName: String
    public var storedAt: Date
    public var expiresAt: Date
    public var sizeBytes: Int
    @Attribute(.externalStorage) public var payload: Data

    public init(cacheKey: String, sourceName: String, payload: Data, ttl: TimeInterval) {
        self.cacheKey = cacheKey
        self.sourceName = sourceName
        self.storedAt = Date()
        self.expiresAt = Date().addingTimeInterval(ttl)
        self.sizeBytes = payload.count
        self.payload = payload
    }
}

@Model
public final class ArticleBookmarkRecord {
    @Attribute(.unique) public var articleID: String
    public var isFavorite: Bool
    public var lastViewedAt: Date?

    public init(articleID: String, isFavorite: Bool = false, lastViewedAt: Date? = nil) {
        self.articleID = articleID
        self.isFavorite = isFavorite
        self.lastViewedAt = lastViewedAt
    }
}
