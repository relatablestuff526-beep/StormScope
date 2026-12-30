import Foundation
import CoreLocation
import Observation

/// Observable CoreLocation manager providing GPS coordinates and reverse-geocoded place names.
@Observable
public final class LocationService: NSObject, CLLocationManagerDelegate, @unchecked Sendable {
    public static let shared = LocationService()

    public private(set) var authorizationStatus: CLAuthorizationStatus
    public private(set) var lastLocation: CLLocation?
    public private(set) var lastPlaceName: String?
    public private(set) var lastErrorMessage: String?
    public private(set) var isUpdating: Bool = false

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var continuation: CheckedContinuation<CLLocation, Error>?

    public override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    public func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    public func requestCurrentLocation() async throws -> WeatherLocation {
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        if authorizationStatus == .denied || authorizationStatus == .restricted {
            throw StormScopeError.locationUnavailable("Location access is denied in iOS Settings.")
        }

        isUpdating = true
        defer { isUpdating = false }

        let loc = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<CLLocation, Error>) in
            self.continuation?.resume(throwing: StormScopeError.locationUnavailable("Superseded by new request"))
            self.continuation = cont
            self.manager.requestLocation()
        }
        self.lastLocation = loc
        let placemark = try? await geocoder.reverseGeocodeLocation(loc).first
        let name = placemark?.locality ?? placemark?.subAdministrativeArea ?? "Current Location"
        let state = placemark?.administrativeArea ?? ""
        let county = placemark?.subAdministrativeArea
        self.lastPlaceName = name
        self.lastErrorMessage = nil

        return WeatherLocation(
            id: "gps-current",
            name: name,
            subtitle: [county, state].compactMap { $0 }.joined(separator: ", "),
            county: county,
            stateCode: state.count == 2 ? state : String(state.prefix(2)).uppercased(),
            latitude: loc.coordinate.latitude,
            longitude: loc.coordinate.longitude,
            isFavorite: false,
            isDefault: false,
            isCurrentGPS: true,
            sortOrder: -1
        )
    }

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        lastLocation = latest
        continuation?.resume(returning: latest)
        continuation = nil
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        lastErrorMessage = error.localizedDescription
        continuation?.resume(throwing: StormScopeError.locationUnavailable(error.localizedDescription))
        continuation = nil
    }
}
