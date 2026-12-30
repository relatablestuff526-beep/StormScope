import SwiftUI
import UIKit
import SwiftData
import Charts
import MapKit

/// Hub Seven: Observation Journal (SwiftData) & Comprehensive SKYWARN Reference Center.
public struct ObservationsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FieldObservationRecord.observedAt, order: .reverse) private var records: [FieldObservationRecord]

    @Bindable public var appState: AppState
    @State private var selectedTab: Int = 0 // 0 = Journal, 1 = Map & Charts, 2 = SKYWARN
    @State private var searchText: String = ""
    @State private var filterPhenomenon: SkywarnPhenomenon? = nil
    @State private var showEditor: Bool = false
    @State private var editingRecord: FieldObservationRecord?
    @State private var exportFormat: ObservationExportFormat = .csv
    @State private var exportURL: URL?

    public init(appState: AppState) {
        self.appState = appState
    }

    private var filteredRecords: [FieldObservationRecord] {
        records.filter { rec in
            if let f = filterPhenomenon, rec.phenomenon != f { return false }
            if !searchText.isEmpty {
                let q = searchText.lowercased()
                return rec.locationName.lowercased().contains(q)
                    || rec.notes.lowercased().contains(q)
                    || rec.phenomenonRaw.lowercased().contains(q)
            }
            return true
        }
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                DisclaimerBanner(text: StormConstants.skywarnSafetyDisclaimer, icon: "exclamationmark.triangle.fill", tint: StormTheme.accentAmber)

                Picker("View", selection: $selectedTab) {
                    Text("Journal (\(records.count))").tag(0)
                    Text("Map & Charts").tag(1)
                    Text("SKYWARN").tag(2)
                }
                .pickerStyle(.segmented)

                switch selectedTab {
                case 0: journalSection
                case 1: mapAndChartsSection
                default: skywarnSection
                }
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .sheet(isPresented: $showEditor) {
            ObservationEditorView(defaultLocation: appState.selectedLocation)
        }
        .sheet(item: $editingRecord) { rec in
            ObservationEditorView(existing: rec, defaultLocation: appState.selectedLocation)
        }
    }

    private var journalSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                TextField("Search observations…", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                Button {
                    StormHaptics.impact(.light)
                    showEditor = true
                } label: {
                    Label("Log", systemImage: "plus")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.borderedProminent)
                .tint(StormTheme.accentBlue)
            }

            // Export Row
            if !records.isEmpty {
                HStack {
                    Picker("Export Format", selection: $exportFormat) {
                        ForEach(ObservationExportFormat.allCases) { f in
                            Text(f.rawValue).tag(f)
                        }
                    }
                    .pickerStyle(.menu)
                    Spacer()
                    if let url = makeExportURL() {
                        ShareLink(item: url) {
                            Label("Export \(exportFormat.rawValue)", systemImage: "square.and.arrow.up")
                                .font(.caption.weight(.bold))
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            // Phenomenon Filter Chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    chip("All", nil)
                    ForEach(SkywarnPhenomenon.allCases) { p in
                        chip(p.rawValue, p)
                    }
                }
            }

            if filteredRecords.isEmpty {
                StormEmptyStateView(
                    icon: "binoculars.fill",
                    title: "No Field Observations",
                    message: "Record local temperatures, wind gusts, hail measurements, cloud photos, and storm reports offline in SwiftData.",
                    actionTitle: "Log First Observation"
                ) {
                    showEditor = true
                }
            } else {
                ForEach(filteredRecords, id: \.id) { rec in
                    GlassCard(padding: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: rec.phenomenon.sfSymbol)
                                    .foregroundStyle(StormTheme.accentCyan)
                                Text(rec.phenomenonRaw)
                                    .font(.subheadline.weight(.bold))
                                Spacer()
                                Menu {
                                    Button("Edit") { editingRecord = rec }
                                    Button("Delete", role: .destructive) {
                                        modelContext.delete(rec)
                                        try? modelContext.save()
                                    }
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                }
                            }
                            Text("\(rec.locationName) · \(StormDateFormatters.monthDayTime(from: rec.observedAt))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 12) {
                                if let t = rec.temperatureC {
                                    Text(StormUnitConverter.formatTemperature(t, prefs: appState.unitPreferences))
                                        .font(.caption.weight(.semibold).monospacedDigit())
                                }
                                if let w = rec.windSpeedMs {
                                    Text("Wind \(StormUnitConverter.formatWind(w, prefs: appState.unitPreferences))")
                                        .font(.caption.monospacedDigit())
                                }
                                if let p = rec.pressureHPa {
                                    Text(StormUnitConverter.formatPressure(p, prefs: appState.unitPreferences))
                                        .font(.caption.monospacedDigit())
                                }
                            }
                            if !rec.notes.isEmpty {
                                Text(rec.notes)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            if let data = rec.photoData, let img = UIImage(data: data) {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(maxHeight: 130)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                    .onTapGesture {
                        editingRecord = rec
                    }
                }
            }
        }
    }

    private var mapAndChartsSection: some View {
        VStack(spacing: 12) {
            let geotagged = records.filter { $0.latitude != nil && $0.longitude != nil }
            if geotagged.isEmpty {
                StormEmptyStateView(icon: "map", title: "No Geotagged Entries", message: "Log observations with GPS coordinates to plot them on the map and track trends.")
            } else {
                Map {
                    ForEach(geotagged, id: \.id) { rec in
                        Marker(
                            rec.phenomenonRaw,
                            systemImage: rec.phenomenon.sfSymbol,
                            coordinate: CLLocationCoordinate2D(latitude: rec.latitude!, longitude: rec.longitude!)
                        )
                        .tint(StormTheme.accentCyan)
                    }
                }
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }

            let tempRecs = records.filter { $0.temperatureC != nil }.sorted { $0.observedAt < $1.observedAt }
            if tempRecs.count >= 2 {
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow(title: "Logged Temperature History", icon: "chart.xyaxis.line")
                        Chart(tempRecs, id: \.id) { rec in
                            LineMark(
                                x: .value("Date", rec.observedAt),
                                y: .value("Temp", StormUnitConverter.convertTemperature(rec.temperatureC!, from: .celsius, to: appState.unitPreferences.temperature))
                            )
                            .foregroundStyle(StormTheme.accentOrange)
                            PointMark(
                                x: .value("Date", rec.observedAt),
                                y: .value("Temp", StormUnitConverter.convertTemperature(rec.temperatureC!, from: .celsius, to: appState.unitPreferences.temperature))
                            )
                            .foregroundStyle(StormTheme.accentCyan)
                        }
                        .frame(height: 160)
                    }
                }
            }

            let grouped = Dictionary(grouping: records, by: { $0.phenomenonRaw })
            if !grouped.isEmpty {
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow(title: "Observations by Phenomenon", icon: "chart.bar.fill")
                        Chart(grouped.sorted(by: { $0.value.count > $1.value.count }), id: \.key) { pair in
                            BarMark(
                                x: .value("Count", pair.value.count),
                                y: .value("Type", pair.key)
                            )
                            .foregroundStyle(StormTheme.accentBlue.gradient)
                        }
                        .frame(height: max(120, CGFloat(grouped.count * 28)))
                    }
                }
            }
        }
    }

    private var skywarnSection: some View {
        VStack(spacing: 12) {
            GlassCard(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderRow(title: "Official NWS Reporting Channels", icon: "phone.fill", accent: StormTheme.accentEmerald)
                    ForEach(SkywarnReferenceData.officialChannels, id: \.title) { ch in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(ch.title).font(.caption.weight(.bold))
                                Spacer()
                                if let u = ch.url, let url = URL(string: u) {
                                    Link("Open", destination: url)
                                        .font(.caption2.weight(.bold))
                                }
                            }
                            Text(ch.detail).font(.caption2).foregroundStyle(.secondary)
                        }
                        Divider().opacity(0.2)
                    }
                }
            }

            ForEach(SkywarnReferenceData.sections) { sec in
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: sec.sfSymbol).foregroundStyle(StormTheme.accentBlue)
                            Text(sec.title).font(.subheadline.weight(.bold))
                            Spacer()
                            Text(sec.category)
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(StormTheme.accentAmber.opacity(0.18), in: Capsule())
                                .foregroundStyle(StormTheme.accentAmber)
                        }
                        Text("Threshold: \(sec.reportingThreshold)")
                            .font(.caption2.weight(.semibold))
                        Text("Safety: \(sec.safetyNote)")
                            .font(.caption2)
                            .foregroundStyle(StormTheme.accentOrange)
                        Divider().opacity(0.2)
                        ForEach(sec.checklistItems, id: \.self) { item in
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "checkmark.square")
                                    .font(.caption2)
                                    .foregroundStyle(StormTheme.accentCyan)
                                Text(item).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func chip(_ title: String, _ p: SkywarnPhenomenon?) -> some View {
        let selected = filterPhenomenon == p
        return Button {
            filterPhenomenon = p
        } label: {
            Text(title)
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundStyle(selected ? .white : StormTheme.primaryText(for: colorScheme))
                .background(selected ? StormTheme.accentBlue : StormTheme.cardFill(for: colorScheme), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func makeExportURL() -> URL? {
        let items = filteredRecords.map { rec in
            ObservationExporter.ExportItem(
                id: rec.id.uuidString,
                observedAtISO: StormDateFormatters.isoUTCString(from: rec.observedAt),
                locationName: rec.locationName,
                county: rec.county,
                latitude: rec.latitude,
                longitude: rec.longitude,
                phenomenon: rec.phenomenonRaw,
                temperatureC: rec.temperatureC,
                windSpeedMs: rec.windSpeedMs,
                windGustMs: rec.windGustMs,
                windDirectionDeg: rec.windDirectionDeg,
                precipitationMm: rec.precipitationMm,
                visibilityKm: rec.visibilityKm,
                pressureHPa: rec.pressureHPa,
                cloudCondition: rec.cloudCondition,
                notes: rec.notes,
                hasPhoto: rec.photoData != nil
            )
        }
        return ObservationExporter.writeTemporaryFile(items: items, format: exportFormat)
    }
}
