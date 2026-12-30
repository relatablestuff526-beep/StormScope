import XCTest
@testable import StormScope

final class ParsingAndModelsTests: XCTestCase {

    private func fixtureData(_ name: String) throws -> Data {
        let bundle = Bundle(for: Self.self)
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw NSError(domain: "FixtureMissing", code: 404, userInfo: [NSLocalizedDescriptionKey: name])
        }
        return try Data(contentsOf: url)
    }

    func testNWSObservationUnitParsing() throws {
        let data = try fixtureData("nws_observation")
        let obs = NWSDataSource().parseObservation(data: data, stationID: "KDTW")
        XCTAssertNotNil(obs)
        XCTAssertEqual(obs?.temperatureC ?? -99, 1.0, accuracy: 0.01)
        XCTAssertEqual(obs?.dewPointC ?? -99, -4.0, accuracy: 0.01)
        // 14.832 km/h -> 4.12 m/s
        XCTAssertEqual(obs?.windSpeedMs ?? -99, 4.12, accuracy: 0.02)
        // 101896.44 Pa -> 1018.96 hPa
        XCTAssertEqual(obs?.pressureHPa ?? -99, 1018.96, accuracy: 0.05)
        // 16093.44 m -> 16.093 km
        XCTAssertEqual(obs?.visibilityKm ?? -99, 16.093, accuracy: 0.02)
        XCTAssertNil(obs?.precipitationLastHourMm)
    }

    func testNWSAlertsParsingSortingAndExpiry() throws {
        let data = try fixtureData("nws_alerts")
        let alerts = try NWSDataSource().parseAlerts(data: data)
        XCTAssertEqual(alerts.count, 2)
        XCTAssertEqual(alerts[0].event, "Severe Thunderstorm Warning")
        XCTAssertEqual(alerts[0].severity, .severe)
        XCTAssertEqual(alerts[0].polygons.count, 1)
        XCTAssertEqual(alerts[0].polygons[0].coordinates.count, 5)
        XCTAssertTrue(alerts[0].isWarning)
        XCTAssertFalse(alerts[0].isExpired)
        XCTAssertTrue(alerts[1].isExpired)
    }

    func testAWCMETARHandlesStringAndNumericVisibility() throws {
        let data = try fixtureData("awc_metar")
        let metars = AviationWeatherDataSource().parseMETARs(data: data)
        XCTAssertEqual(metars.count, 2)
        XCTAssertEqual(metars[0].icaoId, "KDTW")
        XCTAssertEqual(metars[0].visibilityRaw, "10+")
        XCTAssertEqual(metars[0].visibilityKm ?? 0, 16.09, accuracy: 0.1)
        XCTAssertEqual(metars[1].icaoId, "KONZ")
        XCTAssertEqual(metars[1].visibilityKm ?? 0, 9.66, accuracy: 0.1)
        XCTAssertNotNil(metars[1].windGustMs)
    }

    func testRainViewerParsing() throws {
        let data = try fixtureData("rainviewer")
        let frames = RadarDataSource().parseRainViewerFrames(data: data, product: .rainViewerComposite)
        XCTAssertEqual(frames.count, 2)
        XCTAssertTrue(frames[0].tileURLTemplate.contains("https://tilecache.rainviewer.com/v2/radar/abc123/256/{z}/{x}/{y}"))
    }

    func testAFDSectionParsing() {
        let afd = ForecastDiscussion(
            id: "test",
            issuingOffice: "DTX",
            wmoCollectiveID: "FXUS63",
            issuanceTime: Date(),
            productName: "AFD",
            productText: ".KEY MESSAGES...\nMild weather continues.\n.DISCUSSION...\nHigh pressure dominates.&&",
            freshness: FreshnessMetadata(origin: .live, sourceName: "NWS DTX")
        )
        let sections = afd.parsedSections
        XCTAssertEqual(sections.count, 2)
        XCTAssertEqual(sections[0].title, "KEY MESSAGES")
        XCTAssertTrue(sections[1].body.contains("High pressure"))
    }

    func testMercatorBBoxMath() {
        let bbox = RadarTileOverlay.mercatorBBoxString(x: 0, y: 0, z: 0)
        XCTAssertTrue(bbox.contains("-20037508.34"))
        XCTAssertTrue(bbox.contains("20037508.34"))
    }

    func testDateFormatters() {
        let d1 = StormDateFormatters.parseAPIDate("2026-12-30T03:00:00+00:00")
        let d2 = StormDateFormatters.parseAPIDate("2026-12-30T03:00", timeZoneIdentifier: "UTC")
        let d3 = StormDateFormatters.parseAPIDate("Wed, 30 Dec 2026 03:10:42 GMT")
        XCTAssertNotNil(d1)
        XCTAssertNotNil(d2)
        XCTAssertNotNil(d3)
        XCTAssertEqual(StormDateFormatters.utcZuluTime(from: d1!), "03:00Z")
        XCTAssertEqual(StormDateFormatters.relativeExpiration(until: Date().addingTimeInterval(-60)), "Expired")
    }

    func testErrorHandlingDescriptions() {
        let offline = StormScopeError.offline
        XCTAssertNotNil(offline.errorDescription)
        XCTAssertFalse(offline.isRetryable)
        let rate = StormScopeError.rateLimited(source: "NWS", retryAfterSeconds: 5)
        XCTAssertTrue(rate.isRetryable)
    }

    func testOfflineBundlesAndSoutheastMichiganPresets() {
        let radio = OfflineReferenceLoader.loadRadioReference()
        XCTAssertEqual(radio.frequencies.count, 7)
        let lib = OfflineReferenceLoader.loadReferenceLibrary()
        XCTAssertGreaterThanOrEqual(lib.articles.count, 20)
        XCTAssertGreaterThanOrEqual(lib.glossary.count, 50)
        let names = SoutheastMichiganPresets.communities.map(\.name)
        for required in ["Brownstown Township", "Flat Rock", "Riverview", "Woodhaven", "Trenton", "Southgate", "Wyandotte", "Monroe", "Detroit"] {
            XCTAssertTrue(names.contains(required), "Missing preset: \(required)")
        }
    }
}
