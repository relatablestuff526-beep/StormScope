import Foundation
import MapKit

/// Custom MKTileOverlay supporting both standard Slippy XYZ radar tiles (IEM NEXRAD, RainViewer)
/// and NOAA OpenGeo MRMS WMS EPSG:3857 bounding-box tile requests.
public final class RadarTileOverlay: MKTileOverlay {
    public let frameID: String
    private let templateString: String

    public init(frame: RadarFrame) {
        self.frameID = frame.id
        self.templateString = frame.tileURLTemplate
        super.init(urlTemplate: frame.tileURLTemplate.hasPrefix("wms:") ? nil : frame.tileURLTemplate)
        self.canReplaceMapContent = false
        self.tileSize = CGSize(width: 256, height: 256)
        self.minimumZ = 2
        self.maximumZ = 12
    }

    public override func url(forTilePath path: MKTileOverlayPath) -> URL {
        if templateString.hasPrefix("wms:") {
            let layer = String(templateString.dropFirst(4))
            let bbox = mercatorBBox(x: path.x, y: path.y, z: path.z)
            let urlStr = "\(StormConstants.noaaMRMSWMSBaseURL)/\(layer)/ows?service=WMS&request=GetMap&layers=\(layer)&styles=&format=image/png&transparent=true&version=1.1.1&width=256&height=256&srs=EPSG:3857&bbox=\(bbox)"
            return URL(string: urlStr)!
        }

        let resolved = templateString
            .replacingOccurrences(of: "{z}", with: "\(path.z)")
            .replacingOccurrences(of: "{x}", with: "\(path.x)")
            .replacingOccurrences(of: "{y}", with: "\(path.y)")
        return URL(string: resolved) ?? URL(string: "about:blank")!
    }

    /// Computes exact EPSG:3857 Web Mercator bounding box string (`minX,minY,maxX,maxY`).
    public static func mercatorBBoxString(x: Int, y: Int, z: Int) -> String {
        let worldHalf = 20_037_508.342789244
        let n = pow(2.0, Double(z))
        let tileSpan = (2.0 * worldHalf) / n
        let minX = -worldHalf + Double(x) * tileSpan
        let maxX = minX + tileSpan
        let maxY = worldHalf - Double(y) * tileSpan
        let minY = maxY - tileSpan
        return String(format: "%.2f,%.2f,%.2f,%.2f", minX, minY, maxX, maxY)
    }

    private func mercatorBBox(x: Int, y: Int, z: Int) -> String {
        Self.mercatorBBoxString(x: x, y: y, z: z)
    }
}

public final class TaggedPolygon: MKPolygon {
    public var isCountyBoundary: Bool = false
    public var severity: AlertSeverity = .moderate
    public var titleText: String = ""
}

public final class RadarRangeCircle: MKCircle {
    public var ringLabel: String = ""
}

public final class SteeringPolyline: MKPolyline {}
