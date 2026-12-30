# StormScope — Flagship Native iOS Meteorology Workstation

StormScope is a complete, zero-API-key native iOS 17+ meteorology platform built with Swift, SwiftUI, SwiftData, MapKit, CoreLocation, Swift Charts, URLSession, UserNotifications, WidgetKit, and ActivityKit.

> **Zero Paid Services · Zero API Keys · Zero Mandatory Accounts · Zero Custom Backends**

## The Ten Complete Hubs

1. **Weather Command Center** — Current conditions, feels-like, H/L, humidity, dew point, wind compass & gusts, barometric pressure gauge & tendency, visibility, cloud cover, UV index, precipitation, sunrise/sunset, live moon phase disk, US AQI & pollutants, 24h interactive Swift Charts (temp/dew point, precip, wind/gust, pressure history), SwiftData local snapshot history, 7-day & NWS narrative forecast, customizable drag-to-reorder dashboard, and the **Southeast Michigan / NWS DTX Regional Dashboard** (Brownstown Township, Flat Rock, Riverview, Woodhaven, Trenton, Southgate, Wyandotte, Monroe, Detroit, plus Wayne, Monroe, Oakland, and Macomb Counties + live AWC METAR strip).
2. **Advanced Radar** — Interactive MapKit Doppler workstation featuring IEM NEXRAD Base (N0Q) 5-min loop, RainViewer global composite, NOAA/NCEP OpenGeo MRMS Base & Composite WMS layers, IEM Q2 1h/24h precip accumulation, play/pause/scrub/speed controls, NWS warning polygons, live NWS county boundaries, KDTX range rings (50/100/150 mi), legend, timestamps, and estimated 850/500 hPa storm steering vector.
3. **Severe Weather Center** — Official NWS CAP active alerts (Monitored/State/US scopes), polygon map, category filters, full safety instructions, metadata (severity/urgency/certainty/office), local SwiftData alert history & expired alerts, county monitoring preferences, local notifications, and ActivityKit Live Activity tracking.
4. **Forecast Laboratory** — Side-by-side multi-model comparison across **NOAA GFS, DWD ICON, ECCC GEM, and ECMWF IFS 0.25°** (temperature, precipitation, wind + real inter-model spread differences without fabricated confidence scores), 24-hour atmospheric matrix, and parsed official **NWS Area Forecast Discussion (AFD)**.
5. **Satellite & Imagery** — Live **NOAA GOES-19 ABI** sectors (Great Lakes, Upper Midwest, Northeast, CONUS), 6 bands (GeoColor, Band 02 Visible, Band 13 Clean IR, Band 08 Upper WV, Band 09 Mid WV, Sandwich RGB), native ImageIO animated GIF loops, fullscreen pinch-zoom viewer, real `Last-Modified` timestamps, and educational explanations.
6. **Atmospheric Laboratory** — **All 12 interactive calculators** (Heat Index, Wind Chill, Dew Point, Relative Humidity, Wet-Bulb, Temp/Pressure/Wind converters, Density Altitude, Cloud Base, Bolton LCL, Lapse Rate), live Open-Meteo upper-air sounding (`925–250 hPa`, CAPE, CIN, LI, freezing level, bulk shear, 3-level SRH proxy, inversion detector, air mass & front hints), and severe weather ingredient guides.
7. **Observation & SKYWARN** — Full SwiftData observation journal (create/edit/delete/search/filter, GPS auto-fill, `PhotosPicker` attachments, MapKit pins, Swift Charts history, CSV/JSON/TXT export via `ShareLink`) plus a comprehensive SKYWARN spotter reference center & checklists.
8. **Weather Radio & Communications** — Offline searchable reference for **all 7 NOAA Weather Radio frequencies (162.400–162.550 MHz)**, 31 county SAME codes, 16 EAS event codes, 14 NWS WFO offices, alert terminology, WEA overview, and radio programming/preparedness guides.
9. **Meteorology Reference Library** — Offline 22-article encyclopedia with **native SwiftUI vector diagrams** (atmospheric layers, weather fronts, supercell structure, cloud altitudes, radar beam curvature, tropical cyclone), 57-term searchable glossary with abbreviations/symbols, and SwiftData favorites/recently viewed tracking.
10. **Data & System Center** — Live `NWPathMonitor` connectivity, 9-source health matrix with latencies and error telemetry, failed request log, disk/SwiftData cache usage and safe purge controls, version info, and complete source attribution.

## Safety & Hardware Disclaimers

- **Emergency Warning Disclaimer:** StormScope is an informational tool and does **not** replace Wireless Emergency Alerts (WEA), NOAA Weather Radio, outdoor warning sirens, or official emergency management instructions.
- **VHF Radio Limitation:** iPhones lack a 162 MHz VHF receiver and cannot directly tune NOAA Weather Radio broadcasts or transmit EAS/SAME signals without external hardware.
- **SKYWARN Reporting:** StormScope does **not** automatically transmit spotter reports to the National Weather Service; never endanger yourself to observe storms.

## Quick Start

1. Open `StormScope/StormScope.xcodeproj` in **Xcode 16+** on macOS (or regenerate cleanly via `xcodegen generate` from `project.yml`).
2. Select the `StormScope` scheme and any iOS 17+ Simulator.
3. Build & Run (`Cmd+R`) — **no API keys or developer accounts needed** for Simulator builds!
4. See [BUILD.md](BUILD.md), [RELEASE.md](RELEASE.md), [docs/DATA_SOURCES.md](docs/DATA_SOURCES.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), and [docs/LIMITATIONS.md](docs/LIMITATIONS.md).
