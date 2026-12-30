# StormScope Architecture

StormScope uses a modular, protocol-driven MVVM/Repository architecture targeting **iOS 17+** with Swift 5.10 strict concurrency hygiene.

```text
StormScope/
  App/               Entry point, AppState (@Observable), RootView, GlobalSearch, LocationManager, Settings
  Core/              Constants, DataFreshness, StormScopeError, DateFormatters, StormUnitConverter, MeteorologyCalculations, Haptics
  Models/            Canonical SI Codable domain structs (Weather, Alerts, Radar, ForecastLab, Satellite, Atmospheric, Observations, Radio, Reference, Diagnostics, Widgets)
  Networking/        APIClient (actor, throttling, Retry-After, backoff, User-Agent) & NetworkMonitor (NWPathMonitor)
  DataSources/       Protocols + NWSDataSource, OpenMeteoDataSource, AviationWeatherDataSource, RadarDataSource, SatelliteDataSource, WeatherRepository
  Persistence/       SwiftData @Model records, CacheManager (dual-tier SHA-256 memory+disk TTL cache), WidgetSnapshotStore, ObservationExporter
  Location/          CoreLocation async wrapper + CLGeocoder
  Notifications/     UNUserNotificationCenter + BGAppRefreshTask + ActivityKit LiveActivityManager
  DesignSystem/      StormTheme (Dark/Light tokens, gradients, typography, spacing)
  Components/        GlassCard, DataOriginBadge, FreshnessBar, MetricTile, StateViews, WindCompassView, PressureGaugeView, MoonPhaseView, WeatherIconView
  Features/          All 10 Hubs (CommandCenter, Radar, SevereWeather, ForecastLab, Satellite, AtmosphericLab, Observations, WeatherRadio, ReferenceLibrary, DataCenter)
  Widgets/           WidgetKit Home Screen & Lock Screen widgets + ActivityKit Dynamic Island Live Activity
  Resources/         encyclopedia.json, glossary via encyclopedia.json, radio_reference.json, Assets.xcassets (AppIcon + AccentColor), Info.plist, WidgetInfo.plist, PrivacyInfo.xcprivacy
  Tests/             XCTest suites + isolated JSON Fixtures
  UITests/           XCUITest smoke tests
```

## Canonical Internal Units
All weather models store data internally in canonical SI / scientific units (`°C`, `m/s`, `hPa`, `mm`, `km`, `m`), converting strictly at presentation time via `StormUnitConverter`. This prevents rounding drift across conversions, calculators, and Swift Charts.

## Offline & Provenance Strategy
Every dataset carries `FreshnessMetadata` (`live`, `cached`, `estimated`, `unavailable`, or `offlineBundle`). When offline or when an agency endpoint returns 5xx/timeout, `WeatherRepository` falls back to stale-while-offline SHA-256 disk cache entries and stamps the UI badge clearly.
