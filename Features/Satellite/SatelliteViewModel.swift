import Foundation
import Observation

@MainActor
@Observable
public final class SatelliteViewModel {
    public var selectedSector: SatelliteSector = .greatLakes
    public var selectedBand: SatelliteBand = .geoColor
    public var animateLoop: Bool = false
    public var asset: SatelliteAsset?
    public var isLoading: Bool = false
    public var error: StormScopeError?

    private let repository: WeatherRepository

    public init(repository: WeatherRepository = .shared) {
        self.repository = repository
    }

    public var supportsAnimation: Bool {
        selectedSector.animatedGIFName(band: selectedBand) != nil
    }

    public func load() async {
        isLoading = true
        error = nil
        if animateLoop && !supportsAnimation {
            animateLoop = false
        }
        do {
            asset = try await repository.loadSatellite(
                sector: selectedSector,
                band: selectedBand,
                animated: animateLoop && supportsAnimation
            )
        } catch let err as StormScopeError {
            error = err
        } catch {
            self.error = .unknown(source: "NOAA GOES-19", detail: error.localizedDescription)
        }
        isLoading = false
    }
}
