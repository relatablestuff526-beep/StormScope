import SwiftUI
import SwiftData

/// Location manager supporting GPS lookup, live Open-Meteo geocoding, favorites, reordering, default location, and SE MI presets.
public struct LocationManagerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SavedLocationRecord.sortOrder, order: .forward) private var savedRecords: [SavedLocationRecord]

    @Bindable public var appState: AppState
    @State private var searchText = ""
    @State private var searchResults: [GeocodingResult] = []
    @State private var isSearching = false
    @State private var gpsError: String?

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        NavigationStack {
            List {
                // Current GPS
                Section("Current Location") {
                    Button {
                        Task {
                            gpsError = nil
                            do {
                                let loc = try await LocationService.shared.requestCurrentLocation()
                                upsertLocation(loc)
                                appState.selectLocation(loc)
                            } catch {
                                gpsError = error.localizedDescription
                            }
                        }
                    } label: {
                        HStack {
                            Image(systemName: "location.fill")
                                .foregroundStyle(StormTheme.accentBlue)
                            Text("Use Current GPS Location")
                            Spacer()
                            if LocationService.shared.isUpdating {
                                ProgressView()
                            }
                        }
                    }
                    if let gpsError {
                        Text(gpsError).font(.caption2).foregroundStyle(StormTheme.accentAmber)
                    }
                }

                // Live Geocoding Results
                if !searchText.isEmpty {
                    Section("Search Results") {
                        if isSearching {
                            ProgressView("Searching Open-Meteo Geocoding…")
                        } else if searchResults.isEmpty {
                            Text("No matching locations found.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(searchResults) { res in
                                Button {
                                    let loc = res.toWeatherLocation()
                                    upsertLocation(loc)
                                    appState.selectLocation(loc)
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(res.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                        Text(res.displaySubtitle).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                // Saved Locations (Reorderable / Favorite / Default)
                Section("Saved Locations (Drag to Reorder)") {
                    ForEach(savedRecords, id: \.id) { rec in
                        HStack(spacing: 10) {
                            Button {
                                appState.selectLocation(rec.toDomain())
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 5) {
                                        Text(rec.name)
                                            .font(.subheadline.weight(rec.id == appState.selectedLocation.id ? .bold : .medium))
                                            .foregroundStyle(.primary)
                                        if rec.isDefault {
                                            Text("DEFAULT")
                                                .font(.system(size: 8, weight: .bold))
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(StormTheme.accentBlue.opacity(0.2), in: Capsule())
                                                .foregroundStyle(StormTheme.accentBlue)
                                        }
                                    }
                                    Text(rec.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)

                            Spacer()

                            Button {
                                rec.isFavorite.toggle()
                                try? modelContext.save()
                            } label: {
                                Image(systemName: rec.isFavorite ? "star.fill" : "star")
                                    .foregroundStyle(rec.isFavorite ? StormTheme.accentAmber : .secondary)
                            }
                            .buttonStyle(.plain)

                            Button {
                                for other in savedRecords { other.isDefault = false }
                                rec.isDefault = true
                                try? modelContext.save()
                            } label: {
                                Image(systemName: rec.isDefault ? "pin.fill" : "pin")
                                    .foregroundStyle(rec.isDefault ? StormTheme.accentCyan : .secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .onMove(perform: moveLocations)
                    .onDelete(perform: deleteLocations)
                }

                // Quick-Add SE Michigan Presets
                Section("Southeast Michigan Presets (NWS DTX)") {
                    ForEach(SoutheastMichiganPresets.communities) { preset in
                        let exists = savedRecords.contains { $0.id == preset.id }
                        Button {
                            upsertLocation(preset)
                            appState.selectLocation(preset)
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(preset.name).foregroundStyle(.primary)
                                    Text(preset.subtitle).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if exists {
                                    Image(systemName: "checkmark").font(.caption2).foregroundStyle(StormTheme.accentEmerald)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search city or town…")
            .onChange(of: searchText) { _, newVal in
                Task { await runSearch(query: newVal) }
            }
            .navigationTitle("Locations")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { EditButton() }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func runSearch(query: String) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { searchResults = []; return }
        isSearching = true
        searchResults = (try? await WeatherRepository.shared.searchLocations(query: trimmed)) ?? []
        isSearching = false
    }

    private func upsertLocation(_ loc: WeatherLocation) {
        if let existing = savedRecords.first(where: { $0.id == loc.id }) {
            existing.update(from: loc)
        } else {
            var copy = loc
            copy.sortOrder = (savedRecords.map(\.sortOrder).max() ?? 0) + 1
            modelContext.insert(SavedLocationRecord(from: copy))
        }
        try? modelContext.save()
    }

    private func moveLocations(from source: IndexSet, to destination: Int) {
        var mutable = savedRecords
        mutable.move(fromOffsets: source, toOffset: destination)
        for (idx, item) in mutable.enumerated() {
            item.sortOrder = idx
        }
        try? modelContext.save()
    }

    private func deleteLocations(at offsets: IndexSet) {
        for idx in offsets {
            modelContext.delete(savedRecords[idx])
        }
        try? modelContext.save()
    }
}
