import Foundation

/// Explicitly classifies the provenance and freshness of every datum displayed in StormScope.
public enum DataSourceOrigin: String, Codable, Hashable, Sendable {
    case live = "Live"
    case cached = "Cached"
    case estimated = "Estimated"
    case unavailable = "Unavailable"
    case offlineBundle = "Offline Reference"

    public var shortLabel: String {
        switch self {
        case .live: return "LIVE"
        case .cached: return "CACHED"
        case .estimated: return "EST"
        case .unavailable: return "N/A"
        case .offlineBundle: return "OFFLINE"
        }
    }

    public var symbolName: String {
        switch self {
        case .live: return "antenna.radiowaves.left.and.right"
        case .cached: return "clock.arrow.circlepath"
        case .estimated: return "function"
        case .unavailable: return "exclamationmark.triangle"
        case .offlineBundle: return "books.vertical.fill"
        }
    }
}

/// Provenance metadata attached to forecasts, observations, alerts, and imagery.
public struct FreshnessMetadata: Codable, Hashable, Sendable {
    public let origin: DataSourceOrigin
    public let sourceName: String
    public let fetchedAt: Date
    public let validAt: Date?
    public let staleAfter: TimeInterval
    public let attribution: String?

    public init(
        origin: DataSourceOrigin,
        sourceName: String,
        fetchedAt: Date = Date(),
        validAt: Date? = nil,
        staleAfter: TimeInterval = 600,
        attribution: String? = nil
    ) {
        self.origin = origin
        self.sourceName = sourceName
        self.fetchedAt = fetchedAt
        self.validAt = validAt
        self.staleAfter = staleAfter
        self.attribution = attribution
    }

    public func isStale(now: Date = Date()) -> Bool {
        guard origin != .offlineBundle else { return false }
        return now.timeIntervalSince(fetchedAt) > staleAfter
    }

    public func ageDescription(now: Date = Date()) -> String {
        let elapsed = max(0, now.timeIntervalSince(fetchedAt))
        if elapsed < 60 { return "Just now" }
        let minutes = Int(elapsed / 60)
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        if hours < 48 { return "\(hours)h ago" }
        return "\(hours / 24)d ago"
    }

    public func displayStatus(now: Date = Date()) -> String {
        let base = origin == .live && isStale(now: now) ? "STALE" : origin.shortLabel
        return "\(base) · \(ageDescription(now: now))"
    }
}
