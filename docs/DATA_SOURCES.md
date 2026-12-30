# Verified Public Data Sources (Zero API Keys)

All endpoints below were checked live via HTTP requests during development and require **no API keys, no developer tokens, and no accounts**.

| Source | Endpoint | Format | Auth | Purpose | Notes / Attribution |
| --- | --- | --- | --- | --- | --- |
| **National Weather Service (NWS)** | `api.weather.gov/points/{lat},{lon}`, `/observations/latest`, `/forecast`, `/forecast/hourly`, `/alerts/active`, `/zones/county/{id}`, `/products/types/AFD/locations/{cwa}`, `/radar/stations/{id}` | GeoJSON / JSON-LD | None (descriptive `User-Agent` required) | US observations, forecasts, narratives, CAP alerts + polygons, county outlines, AFD discussions, KDTX station metadata | Public domain / NOAA-NWS. Do not pass `limit` query param to `/alerts/active`. |
| **Open-Meteo Forecast** | `api.open-meteo.com/v1/forecast` | JSON | None | Current/hourly/daily forecasts, 48h past history, upper-air pressure levels (`925–250 hPa`), CAPE/CIN/LI, freezing level | Canonical SI params (`celsius`, `ms`, `mm`). Non-commercial free public tier. |
| **Open-Meteo Multi-Model** | `api.open-meteo.com/v1/forecast?...&models=gfs_seamless,icon_seamless,gem_seamless,ecmwf_ifs025` | JSON | None | Forecast Laboratory side-by-side NWP comparison | NOAA GFS, DWD ICON, ECCC GEM, ECMWF Open Data. |
| **Open-Meteo Air Quality** | `air-quality-api.open-meteo.com/v1/air-quality` | JSON | None | US AQI, PM2.5, PM10, O₃, NO₂, SO₂, CO, UV | Free public endpoint. |
| **Open-Meteo Geocoding** | `geocoding-api.open-meteo.com/v1/search` | JSON | None | Global city/town search | Free public endpoint. |
| **Aviation Weather Center** | `aviationweather.gov/api/data/metar?ids=...&format=json` | JSON | None | METAR station reports (`KDTW`, `KONZ`, `KDET`, `KTTF`, `KPTK`, `KARB`, `KMTC`) | `visib` may be string `"10+"` or numeric — safely handled. |
| **Iowa Environmental Mesonet** | `mesonet.agron.iastate.edu/cache/tile.py/1.0.0/{layer}/{z}/{x}/{y}.png` | PNG Slippy Tiles | None | NEXRAD Base N0Q (`-m50m`..current), Q2 1h (`q2-n1p`), Q2 24h (`q2-p24h`) | Respect tile caching; attribute IEM. |
| **RainViewer** | `api.rainviewer.com/public/weather-maps.json` | JSON + PNG Tiles | None | Global composite radar past loop | Public tier returns past frames (`nowcast` empty at verification time). |
| **NOAA / NCEP OpenGeo MRMS** | `opengeo.ncep.noaa.gov/geoserver/conus/{layer}/ows` | WMS 1.1.1 PNG | None | `conus_bref_qcd` (base), `conus_cref_qcd` (composite) | Latest snapshot only in public WMS layer. |
| **NOAA STAR GOES-19 ABI** | `cdn.star.nesdis.noaa.gov/GOES19/ABI/...` | JPEG & GIF | None | `cgl`, `umv`, `ne`, `CONUS` sectors; GeoColor, Band 02/08/09/13, Sandwich; regional GIF loops | Real timestamps read from HTTP `Last-Modified` header. |
