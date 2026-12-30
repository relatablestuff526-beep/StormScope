import SwiftUI
import UIKit
import MapKit

/// UIViewRepresentable MKMapView workstation rendering live radar tile frames, NWS warning polygons,
/// county boundaries, KDTX range rings, location pin, and optional estimated storm steering vector.
public struct RadarMapView: UIViewRepresentable {
    public let centerCoordinate: CLLocationCoordinate2D
    public let spanDelta: Double
    public let recenterToken: Int
    public let activeFrame: RadarFrame?
    public let overlayOpacity: Double
    public let warnings: [WeatherAlert]
    public let countyPolygons: [AlertPolygon]
    public let showWarnings: Bool
    public let showCounties: Bool
    public let showKDTXRings: Bool
    public let steeringVector: StormTrackVector?

    public init(
        centerCoordinate: CLLocationCoordinate2D,
        spanDelta: Double,
        recenterToken: Int,
        activeFrame: RadarFrame?,
        overlayOpacity: Double,
        warnings: [WeatherAlert],
        countyPolygons: [AlertPolygon],
        showWarnings: Bool,
        showCounties: Bool,
        showKDTXRings: Bool,
        steeringVector: StormTrackVector?
    ) {
        self.centerCoordinate = centerCoordinate
        self.spanDelta = spanDelta
        self.recenterToken = recenterToken
        self.activeFrame = activeFrame
        self.overlayOpacity = overlayOpacity
        self.warnings = warnings
        self.countyPolygons = countyPolygons
        self.showWarnings = showWarnings
        self.showCounties = showCounties
        self.showKDTXRings = showKDTXRings
        self.steeringVector = steeringVector
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    public func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.mapType = .mutedStandard
        map.showsUserLocation = true
        map.showsCompass = true
        map.showsScale = true
        map.overrideUserInterfaceStyle = .dark
        let region = MKCoordinateRegion(
            center: centerCoordinate,
            span: MKCoordinateSpan(latitudeDelta: spanDelta, longitudeDelta: spanDelta)
        )
        map.setRegion(region, animated: false)
        return map
    }

    public func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.overlayOpacity = overlayOpacity

        if context.coordinator.lastRecenterToken != recenterToken {
            context.coordinator.lastRecenterToken = recenterToken
            let region = MKCoordinateRegion(
                center: centerCoordinate,
                span: MKCoordinateSpan(latitudeDelta: spanDelta, longitudeDelta: spanDelta)
            )
            map.setRegion(region, animated: true)
        }

        // Update radar tile layer cleanly without flashing unrelated vector overlays
        let newFrameID = activeFrame?.id
        if context.coordinator.currentFrameID != newFrameID {
            let oldTiles = map.overlays.compactMap { $0 as? RadarTileOverlay }
            if let frame = activeFrame {
                let overlay = RadarTileOverlay(frame: frame)
                map.addOverlay(overlay, level: .aboveLabels)
                context.coordinator.currentFrameID = frame.id
            } else {
                context.coordinator.currentFrameID = nil
            }
            if !oldTiles.isEmpty {
                map.removeOverlays(oldTiles)
            }
        }

        // Rebuild vector overlays when toggle/data fingerprint changes
        let fingerprint = "\(showWarnings)-\(warnings.count)-\(showCounties)-\(countyPolygons.count)-\(showKDTXRings)-\(steeringVector?.headingDegrees ?? -1)-\(centerCoordinate.latitude)"
        if context.coordinator.vectorFingerprint != fingerprint {
            context.coordinator.vectorFingerprint = fingerprint
            let nonTile = map.overlays.filter { !($0 is RadarTileOverlay) }
            map.removeOverlays(nonTile)
            map.removeAnnotations(map.annotations)

            // Active location marker
            let locAnn = MKPointAnnotation()
            locAnn.coordinate = centerCoordinate
            locAnn.title = "Selected Location"
            map.addAnnotation(locAnn)

            // KDTX radar station & range rings (50 / 100 / 150 statute miles)
            if showKDTXRings {
                let kdtx = CLLocationCoordinate2D(latitude: StormConstants.dtxRadarLatitude, longitude: StormConstants.dtxRadarLongitude)
                let stAnn = MKPointAnnotation()
                stAnn.coordinate = kdtx
                stAnn.title = "KDTX NEXRAD"
                stAnn.subtitle = "NWS Detroit/Pontiac WSR-88D"
                map.addAnnotation(stAnn)

                for miles in [50.0, 100.0, 150.0] {
                    let circle = RadarRangeCircle(center: kdtx, radius: miles * 1609.344)
                    circle.ringLabel = "\(Int(miles)) mi"
                    map.addOverlay(circle, level: .aboveLabels)
                }
            }

            if showCounties {
                for poly in countyPolygons where poly.coordinates.count >= 3 {
                    var coords = poly.coordinates.map(\.clLocation)
                    let overlay = TaggedPolygon(coordinates: &coords, count: coords.count)
                    overlay.isCountyBoundary = true
                    map.addOverlay(overlay, level: .aboveLabels)
                }
            }

            if showWarnings {
                for alert in warnings {
                    for poly in alert.polygons where poly.coordinates.count >= 3 {
                        var coords = poly.coordinates.map(\.clLocation)
                        let overlay = TaggedPolygon(coordinates: &coords, count: coords.count)
                        overlay.isCountyBoundary = false
                        overlay.severity = alert.severity
                        overlay.titleText = alert.event
                        map.addOverlay(overlay, level: .aboveLabels)
                    }
                }
            }

            if let vector = steeringVector, vector.speedMs > 1.0 {
                let distMeters = vector.speedMs * 3600.0 // 1-hour projected track arrow
                let headingRad = vector.headingDegrees * .pi / 180.0
                let dLat = (distMeters * cos(headingRad)) / 111_320.0
                let dLon = (distMeters * sin(headingRad)) / (111_320.0 * max(0.2, cos(centerCoordinate.latitude * .pi / 180.0)))
                var pts = [
                    centerCoordinate,
                    CLLocationCoordinate2D(latitude: centerCoordinate.latitude + dLat, longitude: centerCoordinate.longitude + dLon)
                ]
                let line = SteeringPolyline(coordinates: &pts, count: 2)
                map.addOverlay(line, level: .aboveLabels)
            }
        }
    }

    public final class Coordinator: NSObject, MKMapViewDelegate {
        var currentFrameID: String?
        var vectorFingerprint: String = ""
        var lastRecenterToken: Int = -1
        var overlayOpacity: Double = 0.78

        public func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tile = overlay as? RadarTileOverlay {
                let renderer = MKTileOverlayRenderer(tileOverlay: tile)
                renderer.alpha = overlayOpacity
                return renderer
            }
            if let poly = overlay as? TaggedPolygon {
                let renderer = MKPolygonRenderer(polygon: poly)
                if poly.isCountyBoundary {
                    renderer.fillColor = UIColor.clear
                    renderer.strokeColor = UIColor.systemCyan.withAlphaComponent(0.55)
                    renderer.lineWidth = 1.4
                    renderer.lineDashPattern = [4, 3]
                } else {
                    let uiColor = UIColor(StormTheme.color(for: poly.severity))
                    renderer.fillColor = uiColor.withAlphaComponent(0.22)
                    renderer.strokeColor = uiColor
                    renderer.lineWidth = 2.0
                }
                return renderer
            }
            if let circle = overlay as? RadarRangeCircle {
                let renderer = MKCircleRenderer(circle: circle)
                renderer.fillColor = UIColor.clear
                renderer.strokeColor = UIColor.systemTeal.withAlphaComponent(0.40)
                renderer.lineWidth = 1.0
                renderer.lineDashPattern = [3, 5]
                return renderer
            }
            if let line = overlay as? SteeringPolyline {
                let renderer = MKPolylineRenderer(polyline: line)
                renderer.strokeColor = UIColor.systemYellow
                renderer.lineWidth = 3.0
                renderer.lineDashPattern = [6, 4]
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
