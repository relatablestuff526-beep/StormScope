import SwiftUI

/// Regional dashboard highlighting all requested Southeast Michigan communities, counties, and NWS DTX.
public struct SoutheastMichiganPanel: View {
    @Environment(\.colorScheme) private var colorScheme
    public let currentLocationID: String
    public let metars: [METARObservation]
    public let unitPrefs: UnitPreferences
    public let onSelectLocation: (WeatherLocation) -> Void
    public let onOpenAlerts: () -> Void
    public let onOpenAFD: () -> Void

    public init(
        currentLocationID: String,
        metars: [METARObservation],
        unitPrefs: UnitPreferences,
        onSelectLocation: @escaping (WeatherLocation) -> Void,
        onOpenAlerts: @escaping () -> Void,
        onOpenAFD: @escaping () -> Void
    ) {
        self.currentLocationID = currentLocationID
        self.metars = metars
        self.unitPrefs = unitPrefs
        self.onSelectLocation = onSelectLocation
        self.onOpenAlerts = onOpenAlerts
        self.onOpenAFD = onOpenAFD
    }

    public var body: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeaderRow(
                    title: "Southeast Michigan · NWS DTX",
                    icon: "map.fill",
                    trailingText: "KDTX Radar",
                    accent: StormTheme.accentCyan
                )

                // NWS Office Summary Header
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(StormConstants.dtxOfficeName)
                            .font(.subheadline.weight(.bold))
                        Text(StormConstants.dtxAddress)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("Phone: \(StormConstants.dtxPhone) · Radar: \(StormConstants.dtxRadarID)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(StormTheme.accentBlue)
                    }
                    Spacer()
                    VStack(spacing: 6) {
                        Button("DTX AFD", action: onOpenAFD)
                            .font(.caption2.weight(.bold))
                            .buttonStyle(.borderedProminent)
                            .tint(StormTheme.accentBlue)
                        Button("Alerts", action: onOpenAlerts)
                            .font(.caption2.weight(.bold))
                            .buttonStyle(.bordered)
                            .tint(StormTheme.accentAmber)
                    }
                }

                Divider().opacity(0.25)

                // Downriver & Metro Communities Quick Grid
                Text("COMMUNITIES")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 8)], spacing: 8) {
                    ForEach(SoutheastMichiganPresets.communities) { place in
                        let selected = place.id == currentLocationID
                        Button {
                            StormHaptics.selection()
                            onSelectLocation(place)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: selected ? "mappin.circle.fill" : "location.fill")
                                    .font(.caption2)
                                Text(place.name.replacingOccurrences(of: " Township", with: " Twp"))
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)
                            .foregroundStyle(selected ? .white : StormTheme.primaryText(for: colorScheme))
                            .background(
                                selected ? StormTheme.accentBlue : StormTheme.subtleFill(for: colorScheme),
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Target Counties Row
                Text("MONITORED COUNTIES (SAME CODES)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SoutheastMichiganPresets.counties.prefix(4)) { county in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(county.name)
                                    .font(.caption2.weight(.bold))
                                Text("UGC \(county.id) · SAME \(county.sameCode)")
                                    .font(.system(size: 9).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(StormTheme.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                    }
                }

                // Live AWC Regional METAR Ticker
                if !metars.isEmpty {
                    Divider().opacity(0.25)
                    HStack {
                        Text("REGIONAL METAR OBSERVATIONS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        DataOriginBadge(origin: .live, customLabel: "AWC")
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(metars) { m in
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(m.icaoId)
                                            .font(.caption.weight(.heavy).monospaced())
                                            .foregroundStyle(StormTheme.accentCyan)
                                        if let cat = m.flightCategory {
                                            Text(cat)
                                                .font(.system(size: 9, weight: .bold))
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(flightCatColor(cat).opacity(0.22), in: Capsule())
                                                .foregroundStyle(flightCatColor(cat))
                                        }
                                    }
                                    Text(StormUnitConverter.formatTemperature(m.tempC, prefs: unitPrefs))
                                        .font(.subheadline.weight(.bold).monospacedDigit())
                                    Text("\(StormUnitConverter.cardinalDirection(fromDegrees: m.windDirDeg)) \(StormUnitConverter.formatWind(m.windSpeedMs, prefs: unitPrefs))")
                                        .font(.system(size: 10).monospacedDigit())
                                        .foregroundStyle(.secondary)
                                    Text("Vis \(m.visibilityRaw ?? "--") mi")
                                        .font(.system(size: 9).monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                .padding(9)
                                .background(StormTheme.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                    }
                }
            }
        }
    }

    private func flightCatColor(_ cat: String) -> Color {
        switch cat.uppercased() {
        case "VFR": return StormTheme.accentEmerald
        case "MVFR": return StormTheme.accentBlue
        case "IFR": return StormTheme.accentCrimson
        case "LIFR": return StormTheme.accentViolet
        default: return .secondary
        }
    }
}
