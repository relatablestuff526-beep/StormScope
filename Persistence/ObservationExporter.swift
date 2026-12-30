import Foundation

/// Pure export helper turning SKYWARN observation records into CSV, JSON, or formatted text logs.
public enum ObservationExporter {
    public struct ExportItem: Codable, Sendable {
        public let id: String
        public let observedAtISO: String
        public let locationName: String
        public let county: String?
        public let latitude: Double?
        public let longitude: Double?
        public let phenomenon: String
        public let temperatureC: Double?
        public let windSpeedMs: Double?
        public let windGustMs: Double?
        public let windDirectionDeg: Double?
        public let precipitationMm: Double?
        public let visibilityKm: Double?
        public let pressureHPa: Double?
        public let cloudCondition: String
        public let notes: String
        public let hasPhoto: Bool
    }

    public static func render(items: [ExportItem], format: ObservationExportFormat) -> Data {
        switch format {
        case .csv:
            return Data(renderCSV(items: items).utf8)
        case .json:
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            return (try? encoder.encode(items)) ?? Data("[]".utf8)
        case .text:
            return Data(renderText(items: items).utf8)
        }
    }

    public static func writeTemporaryFile(items: [ExportItem], format: ObservationExportFormat) -> URL? {
        let data = render(items: items, format: format)
        let name = "StormScope_Observations_\(StormDateFormatters.dayKey(from: Date())).\(format.fileExtension)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    public static func renderCSV(items: [ExportItem]) -> String {
        var lines = ["id,observed_at_utc,location,county,latitude,longitude,phenomenon,temp_c,wind_ms,gust_ms,wind_dir_deg,precip_mm,visib_km,pressure_hpa,clouds,notes,has_photo"]
        for i in items {
            var row: [String] = []
            row.reserveCapacity(17)
            row.append(csvEscape(i.id))
            row.append(csvEscape(i.observedAtISO))
            row.append(csvEscape(i.locationName))
            row.append(csvEscape(i.county ?? ""))
            row.append(i.latitude.map { String(format: "%.5f", $0) } ?? "")
            row.append(i.longitude.map { String(format: "%.5f", $0) } ?? "")
            row.append(csvEscape(i.phenomenon))
            row.append(i.temperatureC.map { String(format: "%.1f", $0) } ?? "")
            row.append(i.windSpeedMs.map { String(format: "%.1f", $0) } ?? "")
            row.append(i.windGustMs.map { String(format: "%.1f", $0) } ?? "")
            row.append(i.windDirectionDeg.map { String(format: "%.0f", $0) } ?? "")
            row.append(i.precipitationMm.map { String(format: "%.2f", $0) } ?? "")
            row.append(i.visibilityKm.map { String(format: "%.1f", $0) } ?? "")
            row.append(i.pressureHPa.map { String(format: "%.1f", $0) } ?? "")
            row.append(csvEscape(i.cloudCondition))
            row.append(csvEscape(i.notes))
            row.append(i.hasPhoto ? "true" : "false")
            lines.append(row.joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    private static func renderText(items: [ExportItem]) -> String {
        var out = [
            "STORMSCOPE SKYWARN OBSERVATION LOG",
            "Generated: \(StormDateFormatters.utcTimestamp(from: Date()))",
            "Disclaimer: Local journal export only — not automatically submitted to NWS.",
            String(repeating: "=", count: 60),
            ""
        ]
        for (idx, item) in items.enumerated() {
            out.append("[\(idx + 1)] \(item.phenomenon.uppercased()) — \(item.locationName)\(item.county.map { " (\($0))" } ?? "")")
            out.append("Time (UTC): \(item.observedAtISO)")
            if let lat = item.latitude, let lon = item.longitude {
                out.append(String(format: "Coordinates: %.5f, %.5f", lat, lon))
            }
            var metrics: [String] = []
            if let t = item.temperatureC { metrics.append(String(format: "T: %.1f°C", t)) }
            if let w = item.windSpeedMs { metrics.append(String(format: "Wind: %.1f m/s", w)) }
            if let g = item.windGustMs { metrics.append(String(format: "Gust: %.1f m/s", g)) }
            if let p = item.pressureHPa { metrics.append(String(format: "P: %.1f hPa", p)) }
            if let pr = item.precipitationMm { metrics.append(String(format: "Precip: %.2f mm", pr)) }
            if !metrics.isEmpty { out.append(metrics.joined(separator: " | ")) }
            out.append("Sky/Clouds: \(item.cloudCondition)")
            if !item.notes.isEmpty { out.append("Notes: \(item.notes)") }
            out.append("")
        }
        return out.joined(separator: "\n")
    }

    private static func csvEscape(_ raw: String) -> String {
        let escaped = raw.replacingOccurrences(of: "\"", with: "\"\"")
        if escaped.contains(",") || escaped.contains("\"") || escaped.contains("\n") {
            return "\"\(escaped)\""
        }
        return escaped
    }
}
