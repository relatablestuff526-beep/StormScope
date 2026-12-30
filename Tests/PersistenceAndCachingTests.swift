import XCTest
import SwiftData
@testable import StormScope

final class PersistenceAndCachingTests: XCTestCase {

    func testCacheManagerStoreLoadAndClear() async {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("StormScopeTestCache-\(UUID().uuidString)")
        let cache = CacheManager(customDirectory: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }

        await cache.store(["city": "Woodhaven"], forKey: "k1", sourceName: "Test", ttl: 60)
        let hit = await cache.load([String: String].self, forKey: "k1", allowStale: false)
        XCTAssertEqual(hit?.value["city"], "Woodhaven")
        XCTAssertFalse(hit?.isExpired ?? true)

        // Expired TTL behavior
        await cache.store(["city": "Detroit"], forKey: "k2", sourceName: "Test", ttl: -1)
        let strictMiss = await cache.load([String: String].self, forKey: "k2", allowStale: false)
        let staleHit = await cache.load([String: String].self, forKey: "k2", allowStale: true)
        XCTAssertNil(strictMiss)
        XCTAssertEqual(staleHit?.value["city"], "Detroit")
        XCTAssertTrue(staleHit?.isExpired ?? false)

        await cache.clearAll()
        let stats = await cache.stats()
        XCTAssertEqual(stats.diskFileCount, 0)
    }

    @MainActor
    func testSwiftDataObservationAndLocationPersistence() throws {
        let schema = Schema([SavedLocationRecord.self, FieldObservationRecord.self, StoredWeatherSnapshotRecord.self, AlertHistoryRecord.self, ArticleBookmarkRecord.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let ctx = container.mainContext

        let obs = FieldObservationRecord(
            locationName: "Flat Rock, MI",
            county: "Wayne County",
            latitude: 42.0964,
            longitude: -83.2922,
            temperatureC: 2.5,
            windSpeedMs: 6.0,
            phenomenonRaw: SkywarnPhenomenon.snow.rawValue,
            notes: "Light flakes accumulating on grass"
        )
        ctx.insert(obs)
        try ctx.save()

        let fetched = try ctx.fetch(FetchDescriptor<FieldObservationRecord>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched[0].locationName, "Flat Rock, MI")
        XCTAssertEqual(fetched[0].phenomenon, .snow)
    }

    func testObservationExporterCSVAndJSON() {
        let item = ObservationExporter.ExportItem(
            id: "obs-1",
            observedAtISO: "2026-12-30T03:00:00Z",
            locationName: "Brownstown, MI",
            county: "Wayne County",
            latitude: 42.1389,
            longitude: -83.2419,
            phenomenon: "Hail",
            temperatureC: 19.0,
            windSpeedMs: 12.0,
            windGustMs: 22.0,
            windDirectionDeg: 240,
            precipitationMm: 10.5,
            visibilityKm: 5.0,
            pressureHPa: 1004.2,
            cloudCondition: "Cumulonimbus",
            notes: "Quarter-size, measured with ruler",
            hasPhoto: false
        )
        let csv = String(data: ObservationExporter.render(items: [item], format: .csv), encoding: .utf8) ?? ""
        XCTAssertTrue(csv.contains("Brownstown, MI"))
        XCTAssertTrue(csv.contains("\"Quarter-size, measured with ruler\"")) // properly quoted

        let jsonData = ObservationExporter.render(items: [item], format: .json)
        XCTAssertGreaterThan(jsonData.count, 50)
    }

    @MainActor
    func testAppStateSelectionSettingsAndDeepLinks() {
        let state = AppState()
        state.unitSystem = .metric
        XCTAssertEqual(state.unitPreferences.temperature, .celsius)

        state.handleDeepLink(URL(string: "stormscope://radar")!)
        XCTAssertEqual(state.selectedHub, .radar)
        state.handleDeepLink(URL(string: "stormscope://skywarn")!)
        XCTAssertEqual(state.selectedHub, .observations)

        let detroit = SoutheastMichiganPresets.communities.first(where: { $0.name == "Detroit" })!
        state.selectLocation(detroit)
        XCTAssertEqual(state.selectedLocation.name, "Detroit")
    }
}
