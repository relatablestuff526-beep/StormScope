import Foundation
import Observation

/// Central live diagnostics store capturing request telemetry, failure history, and service health.
@Observable
public final class DiagnosticsStore: @unchecked Sendable {
    public static let shared = DiagnosticsStore()

    public private(set) var requestLog: [RequestLogEntry] = []
    public private(set) var services: [ServiceHealthRecord] = [
        ServiceHealthRecord(id: "NWS API", name: "National Weather Service API", endpointHost: "api.weather.gov", status: .unavailable, lastSuccessAt: nil, lastErrorMessage: nil, lastLatencyMs: nil, authRequirement: "None (Public + User-Agent)"),
        ServiceHealthRecord(id: "Open-Meteo", name: "Open-Meteo Forecast & Models", endpointHost: "api.open-meteo.com", status: .unavailable, lastSuccessAt: nil, lastErrorMessage: nil, lastLatencyMs: nil, authRequirement: "None (Public)"),
        ServiceHealthRecord(id: "Open-Meteo AQ", name: "Open-Meteo Air Quality", endpointHost: "air-quality-api.open-meteo.com", status: .unavailable, lastSuccessAt: nil, lastErrorMessage: nil, lastLatencyMs: nil, authRequirement: "None (Public)"),
        ServiceHealthRecord(id: "Open-Meteo Geo", name: "Open-Meteo Geocoding", endpointHost: "geocoding-api.open-meteo.com", status: .unavailable, lastSuccessAt: nil, lastErrorMessage: nil, lastLatencyMs: nil, authRequirement: "None (Public)"),
        ServiceHealthRecord(id: "AWC METAR", name: "Aviation Weather Center", endpointHost: "aviationweather.gov", status: .unavailable, lastSuccessAt: nil, lastErrorMessage: nil, lastLatencyMs: nil, authRequirement: "None (Public)"),
        ServiceHealthRecord(id: "IEM NEXRAD", name: "Iowa Environmental Mesonet", endpointHost: "mesonet.agron.iastate.edu", status: .unavailable, lastSuccessAt: nil, lastErrorMessage: nil, lastLatencyMs: nil, authRequirement: "None (Public Tiles)"),
        ServiceHealthRecord(id: "RainViewer", name: "RainViewer Public Radar", endpointHost: "api.rainviewer.com", status: .unavailable, lastSuccessAt: nil, lastErrorMessage: nil, lastLatencyMs: nil, authRequirement: "None (Public)"),
        ServiceHealthRecord(id: "NOAA MRMS", name: "NOAA NCEP OpenGeo WMS", endpointHost: "opengeo.ncep.noaa.gov", status: .unavailable, lastSuccessAt: nil, lastErrorMessage: nil, lastLatencyMs: nil, authRequirement: "None (Public WMS)"),
        ServiceHealthRecord(id: "NOAA GOES-19", name: "NOAA STAR GOES-19 Satellite", endpointHost: "cdn.star.nesdis.noaa.gov", status: .unavailable, lastSuccessAt: nil, lastErrorMessage: nil, lastLatencyMs: nil, authRequirement: "None (Public CDN)")
    ]

    private let maxLogEntries = 100

    public init() {}

    @MainActor
    public func recordRequest(
        source: String,
        urlPath: String,
        statusCode: Int?,
        latencyMs: Int,
        success: Bool,
        errorDetail: String? = nil
    ) {
        let entry = RequestLogEntry(
            source: source,
            urlPath: urlPath,
            statusCode: statusCode,
            latencyMs: latencyMs,
            success: success,
            errorDetail: errorDetail
        )
        requestLog.insert(entry, at: 0)
        if requestLog.count > maxLogEntries {
            requestLog.removeLast(requestLog.count - maxLogEntries)
        }

        if let idx = services.firstIndex(where: { $0.id == source }) {
            services[idx].lastLatencyMs = latencyMs
            if success {
                services[idx].status = .live
                services[idx].lastSuccessAt = Date()
                services[idx].lastErrorMessage = nil
            } else {
                services[idx].lastErrorMessage = errorDetail ?? "Request failed"
                if services[idx].lastSuccessAt != nil {
                    services[idx].status = .cached
                } else {
                    services[idx].status = .unavailable
                }
            }
        }
    }

    @MainActor
    public func clearLog() {
        requestLog.removeAll()
    }

    public var failedRequests: [RequestLogEntry] {
        requestLog.filter { !$0.success }
    }
}
