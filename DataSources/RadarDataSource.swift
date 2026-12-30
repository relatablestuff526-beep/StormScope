import Foundation

/// Aggregates legitimate public radar tile sources:
/// - Iowa Environmental Mesonet (IEM) NEXRAD N0Q time-stepped composite + Q2 precip accumulation
/// - RainViewer public radar frames
/// - NOAA/NCEP OpenGeo MRMS WMS layers (`conus_bref_qcd`, `conus_cref_qcd`)
public struct RadarDataSource: RadarDataSourceProtocol, Sendable {
    private let client: APIClient
    private let nws: NWSDataSource

    public init(client: APIClient = .shared, nws: NWSDataSource = NWSDataSource()) {
        self.client = client
        self.nws = nws
    }

    public func fetchFrames(for product: RadarProduct) async throws -> [RadarFrame] {
        let now = Date()
        switch product {
        case .rainViewerComposite:
            let resp = try await client.get(url: StormConstants.rainViewerMetaURL, sourceName: "RainViewer")
            return parseRainViewerFrames(data: resp.data, product: product)

        case .iemNexradBase:
            // IEM provides 5-minute lagged NEXRAD N0Q mosaic tiles: m50m .. m05m + latest
            let offsets = [50, 45, 40, 35, 30, 25, 20, 15, 10, 5, 0]
            let roundedNow = Date(timeIntervalSince1970: floor(now.timeIntervalSince1970 / 300.0) * 300.0)
            return offsets.map { minsAgo in
                let layer = minsAgo == 0
                    ? "nexrad-n0q-900913"
                    : String(format: "nexrad-n0q-900913-m%02dm", minsAgo)
                let ts = roundedNow.addingTimeInterval(TimeInterval(-minsAgo * 60))
                return RadarFrame(
                    id: "iem-n0q-\(minsAgo)",
                    timestamp: ts,
                    product: product,
                    tileURLTemplate: "\(StormConstants.iemTileBaseURL)/\(layer)/{z}/{x}/{y}.png",
                    isPast: true
                )
            }

        case .noaaMRMSBase:
            return [
                RadarFrame(
                    id: "mrms-bref-latest",
                    timestamp: now,
                    product: product,
                    tileURLTemplate: "wms:conus_bref_qcd",
                    isPast: true
                )
            ]

        case .noaaMRMSComposite:
            return [
                RadarFrame(
                    id: "mrms-cref-latest",
                    timestamp: now,
                    product: product,
                    tileURLTemplate: "wms:conus_cref_qcd",
                    isPast: true
                )
            ]

        case .iemQ2Precip1h:
            return [
                RadarFrame(
                    id: "iem-q2-1h",
                    timestamp: now,
                    product: product,
                    tileURLTemplate: "\(StormConstants.iemTileBaseURL)/q2-n1p-900913/{z}/{x}/{y}.png",
                    isPast: true
                )
            ]

        case .iemQ2Precip24h:
            return [
                RadarFrame(
                    id: "iem-q2-24h",
                    timestamp: now,
                    product: product,
                    tileURLTemplate: "\(StormConstants.iemTileBaseURL)/q2-p24h-900913/{z}/{x}/{y}.png",
                    isPast: true
                )
            ]
        }
    }

    public func parseRainViewerFrames(data: Data, product: RadarProduct) -> [RadarFrame] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let host = json["host"] as? String,
              let radar = json["radar"] as? [String: Any] else {
            return []
        }
        var frames: [RadarFrame] = []
        if let past = radar["past"] as? [[String: Any]] {
            for item in past {
                if let ts = (item["time"] as? NSNumber)?.doubleValue,
                   let path = item["path"] as? String {
                    frames.append(RadarFrame(
                        id: "rv-past-\(Int(ts))",
                        timestamp: Date(timeIntervalSince1970: ts),
                        product: product,
                        tileURLTemplate: "\(host)\(path)/256/{z}/{x}/{y}/2/1_1.png",
                        isPast: true
                    ))
                }
            }
        }
        if let nowcast = radar["nowcast"] as? [[String: Any]] {
            for item in nowcast {
                if let ts = (item["time"] as? NSNumber)?.doubleValue,
                   let path = item["path"] as? String {
                    frames.append(RadarFrame(
                        id: "rv-fcst-\(Int(ts))",
                        timestamp: Date(timeIntervalSince1970: ts),
                        product: product,
                        tileURLTemplate: "\(host)\(path)/256/{z}/{x}/{y}/2/1_1.png",
                        isPast: false
                    ))
                }
            }
        }
        return frames
    }

    public func fetchStationInfo(stationID: String) async throws -> RadarStationInfo {
        try await nws.fetchRadarStation(stationID: stationID)
    }
}
