import SwiftUI
import MapKit

public struct AlertDetailView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    public let alert: WeatherAlert
    public let locationName: String
    public let onStartLiveActivity: () -> Void

    public init(alert: WeatherAlert, locationName: String, onStartLiveActivity: @escaping () -> Void) {
        self.alert = alert
        self.locationName = locationName
        self.onStartLiveActivity = onStartLiveActivity
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    GlassCard(padding: 16, accentBorder: StormTheme.color(for: alert.severity)) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: alert.category.sfSymbol)
                                    .font(.title2)
                                    .foregroundStyle(StormTheme.color(for: alert.severity))
                                SeverityPill(severity: alert.severity)
                                Spacer()
                                if alert.isExpired {
                                    Text("EXPIRED")
                                        .font(.caption2.weight(.heavy))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Text(alert.event)
                                .font(.title2.weight(.bold))
                            if let headline = alert.headline {
                                Text(headline)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Text(StormDateFormatters.relativeExpiration(until: alert.ends ?? alert.expires))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(StormTheme.color(for: alert.severity))
                        }
                    }

                    // Structured CAP Metadata
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        metaChip("URGENCY", alert.urgency)
                        metaChip("CERTAINTY", alert.certainty)
                        metaChip("ISSUING OFFICE", alert.senderName)
                        metaChip("RESPONSE", alert.response ?? "Monitor")
                    }

                    if !alert.polygons.isEmpty {
                        Map {
                            ForEach(alert.polygons) { poly in
                                MapPolygon(coordinates: poly.coordinates.map(\.clLocation))
                                    .foregroundStyle(StormTheme.color(for: alert.severity).opacity(0.28))
                                    .stroke(StormTheme.color(for: alert.severity), lineWidth: 2)
                            }
                        }
                        .frame(height: 190)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    GlassCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionHeaderRow(title: "Affected Counties / Zones", icon: "mappin.and.ellipse")
                            Text(alert.areaDesc)
                                .font(.subheadline)
                            if !alert.sameCodes.isEmpty {
                                Text("SAME Codes: \(alert.sameCodes.joined(separator: ", "))")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if let inst = alert.instruction, !inst.isEmpty {
                        GlassCard(padding: 14, accentBorder: StormTheme.accentEmerald.opacity(0.55)) {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionHeaderRow(title: "Official Safety Instructions", icon: "shield.checkered", accent: StormTheme.accentEmerald)
                                Text(inst)
                                    .font(.subheadline)
                            }
                        }
                    }

                    GlassCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionHeaderRow(title: "Official NWS Description", icon: "doc.text.fill")
                            Text(alert.descriptionText)
                                .font(.footnote.monospaced())
                                .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                        }
                    }

                    // Timestamps & Actions
                    GlassCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionHeaderRow(title: "Alert Timestamps", icon: "clock.fill")
                            if let s = alert.sent { Text("Sent: \(StormDateFormatters.monthDayTime(from: s))").font(.caption) }
                            if let e = alert.effective { Text("Effective: \(StormDateFormatters.monthDayTime(from: e))").font(.caption) }
                            if let x = alert.ends ?? alert.expires { Text("Expires: \(StormDateFormatters.monthDayTime(from: x))").font(.caption) }
                        }
                    }

                    HStack(spacing: 10) {
                        if let url = alert.webURL {
                            Link(destination: url) {
                                Label("Official NWS Link", systemImage: "safari")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(StormTheme.accentBlue)
                        }
                        if !alert.isExpired {
                            Button(action: onStartLiveActivity) {
                                Label("Track Live", systemImage: "bell.badge.fill")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(StormTheme.accentOrange)
                        }
                    }

                    DisclaimerBanner(text: StormConstants.emergencyDisclaimer)
                }
                .padding()
            }
            .navigationTitle("Alert Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    ShareLink(item: "\(alert.event) — \(alert.areaDesc)\n\(alert.headline ?? "")\nIssued by \(alert.senderName)") {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
    }

    private func metaChip(_ title: String, _ value: String) -> some View {
        GlassCard(padding: 10, cornerRadius: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.bold))
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
