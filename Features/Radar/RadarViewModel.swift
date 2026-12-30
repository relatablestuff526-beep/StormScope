import Foundation
import Observation

@MainActor
@Observable
public final class RadarViewModel {
    public var selectedProduct: RadarProduct = .iemNexradBase
    public var frames: [RadarFrame] = []
    public var frameIndex: Int = 0
    public var isPlaying: Bool = false
    public var playbackSpeed: Double = 1.0 // 0.5x, 1.0x, 2.0x
    public var overlayOpacity: Double = 0.78
    public var showWarnings: Bool = true
    public var showCounties: Bool = true
    public var showKDTXRings: Bool = true
    public var showSteeringVector: Bool = true

    public var warnings: [WeatherAlert] = []
    public var countyPolygons: [AlertPolygon] = []
    public var steeringVector: StormTrackVector?
    public var isLoading: Bool = false
    public var lastRefreshedAt: Date?
    public var error: StormScopeError?
    public var recenterToken: Int = 0
    public var focusSpan: Double = 2.6

    private var animationTask: Task<Void, Never>?
    private let repository: WeatherRepository

    public init(repository: WeatherRepository = .shared) {
        self.repository = repository
    }

    public var activeFrame: RadarFrame? {
        guard !frames.isEmpty else { return nil }
        let safe = max(0, min(frameIndex, frames.count - 1))
        return frames[safe]
    }

    public func load(location: WeatherLocation) async {
        isLoading = true
        error = nil
        do {
            let loaded = try await repository.loadRadarFrames(product: selectedProduct)
            frames = loaded
            frameIndex = max(0, loaded.count - 1)
            lastRefreshedAt = Date()
        } catch let err as StormScopeError {
            error = err
            frames = []
        } catch {
            self.error = .unknown(source: "Radar", detail: error.localizedDescription)
        }

        // Load official active warnings for state/area
        if let alertRes = try? await repository.loadAlerts(area: location.stateCode.count == 2 ? location.stateCode : nil) {
            warnings = alertRes.alerts
        }

        // Load authentic NWS county geometries for SE Michigan core counties
        if countyPolygons.isEmpty && (location.stateCode == "MI" || location.nwsOffice == "DTX") {
            var collected: [AlertPolygon] = []
            for zone in ["MIC163", "MIC115", "MIC125", "MIC099"] {
                if let polys = try? await repository.loadCountyGeometry(zoneID: zone) {
                    collected.append(contentsOf: polys)
                }
            }
            countyPolygons = collected
        }

        // Estimate synoptic steering motion vector from live Open-Meteo 850/500 hPa winds
        if let upper = try? await repository.loadUpperAir(location: location),
           let nowHour = upper.hours.min(by: { abs($0.time.timeIntervalSinceNow) < abs($1.time.timeIntervalSinceNow) }),
           let l850 = nowHour.levels.first(where: { $0.pressureHPa == 850 }),
           let l500 = nowHour.levels.first(where: { $0.pressureHPa == 500 }),
           let s850 = l850.windSpeedMs, let d850 = l850.windDirectionDeg,
           let s500 = l500.windSpeedMs, let d500 = l500.windDirectionDeg {
            let motion = MeteorologyCalculations.estimatedSteeringMotion(
                wind850SpeedMs: s850, wind850DirDeg: d850,
                wind500SpeedMs: s500, wind500DirDeg: d500
            )
            steeringVector = StormTrackVector(
                speedMs: motion.speedMs,
                headingDegrees: motion.headingDeg,
                sourceDescription: "Est. from 850/500 hPa model steering wind",
                origin: .estimated
            )
        }

        isLoading = false
    }

    public func switchProduct(_ product: RadarProduct, location: WeatherLocation) async {
        stopPlayback()
        selectedProduct = product
        await load(location: location)
    }

    public func togglePlayback() {
        if isPlaying {
            stopPlayback()
        } else {
            guard frames.count > 1 else { return }
            isPlaying = true
            animationTask = Task {
                while !Task.isCancelled && isPlaying {
                    let delayNs = UInt64((0.75 / max(0.25, playbackSpeed)) * 1_000_000_000)
                    try? await Task.sleep(nanoseconds: delayNs)
                    guard !Task.isCancelled, isPlaying, !frames.isEmpty else { break }
                    frameIndex = (frameIndex + 1) % frames.count
                }
            }
        }
    }

    public func stopPlayback() {
        isPlaying = false
        animationTask?.cancel()
        animationTask = nil
    }

    public func stepFrame(delta: Int) {
        stopPlayback()
        guard !frames.isEmpty else { return }
        frameIndex = (frameIndex + delta + frames.count) % frames.count
    }

    public func recenter(span: Double = 2.6) {
        focusSpan = span
        recenterToken += 1
    }
}
