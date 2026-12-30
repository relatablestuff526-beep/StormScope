import Foundation

/// Centralized, thread-safe date parsing and meteorological timestamp formatting.
public enum StormDateFormatters {
    private static let isoWithFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoStandard: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private static func makeFormatter(_ format: String, timeZone: TimeZone = .current) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = timeZone
        f.dateFormat = format
        return f
    }

    /// Parses NWS ISO-8601 timestamps (with offsets/fractional seconds), Open-Meteo local/GMT timestamps,
    /// and HTTP Last-Modified RFC-1123 headers.
    public static func parseAPIDate(_ raw: String?, timeZoneIdentifier: String? = nil) -> Date? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        if let d = isoWithFractional.date(from: raw) { return d }
        if let d = isoStandard.date(from: raw) { return d }

        let tz = timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? TimeZone(secondsFromGMT: 0)!
        let patterns = [
            "yyyy-MM-dd'T'HH:mm",
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd",
            "EEE, dd MMM yyyy HH:mm:ss zzz"
        ]
        for pattern in patterns {
            let f = makeFormatter(pattern, timeZone: pattern.contains("zzz") ? TimeZone(secondsFromGMT: 0)! : tz)
            if let d = f.date(from: raw) { return d }
        }
        return nil
    }

    public static func hourLabel(from date: Date, timeZone: TimeZone = .current) -> String {
        makeFormatter("ha", timeZone: timeZone).string(from: date).lowercased()
    }

    public static func shortTime(from date: Date, timeZone: TimeZone = .current) -> String {
        makeFormatter("h:mm a", timeZone: timeZone).string(from: date)
    }

    public static func utcZuluTime(from date: Date) -> String {
        makeFormatter("HH:mm'Z'", timeZone: TimeZone(secondsFromGMT: 0)!).string(from: date)
    }

    public static func utcTimestamp(from date: Date) -> String {
        makeFormatter("MMM d, HH:mm 'UTC'", timeZone: TimeZone(secondsFromGMT: 0)!).string(from: date)
    }

    public static func weekdayShort(from date: Date, timeZone: TimeZone = .current) -> String {
        makeFormatter("EEE", timeZone: timeZone).string(from: date)
    }

    public static func monthDayTime(from date: Date, timeZone: TimeZone = .current) -> String {
        makeFormatter("MMM d, h:mm a", timeZone: timeZone).string(from: date)
    }

    public static func isoUTCString(from date: Date) -> String {
        isoStandard.string(from: date)
    }

    public static func dayKey(from date: Date, timeZone: TimeZone = .current) -> String {
        makeFormatter("yyyy-MM-dd", timeZone: timeZone).string(from: date)
    }

    public static func relativeExpiration(until date: Date?, now: Date = Date()) -> String {
        guard let date else { return "Unknown expiration" }
        let seconds = date.timeIntervalSince(now)
        if seconds <= 0 { return "Expired" }
        let mins = Int(seconds / 60)
        if mins < 60 { return "Expires in \(max(1, mins))m" }
        let hrs = mins / 60
        let remMins = mins % 60
        if hrs < 24 {
            return remMins > 0 ? "Expires in \(hrs)h \(remMins)m" : "Expires in \(hrs)h"
        }
        let days = hrs / 24
        return "Expires in \(days)d \(hrs % 24)h"
    }
}
