import SwiftUI
import SwiftData

/// Cross-app Global Search across hubs, saved/preset locations, encyclopedia articles, glossary, SAME codes, and observations.
public struct GlobalSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var observations: [FieldObservationRecord]

    @Bindable public var appState: AppState
    @State private var query = ""
    @State private var library = OfflineReferenceLoader.loadReferenceLibrary()
    @State private var radio = OfflineReferenceLoader.loadRadioReference()

    public init(appState: AppState) {
        self.appState = appState
    }

    private var q: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    public var body: some View {
        NavigationStack {
            List {
                let hubs = AppHub.allCases.filter { q.isEmpty || $0.fullTitle.localizedCaseInsensitiveContains(q) || $0.rawValue.localizedCaseInsensitiveContains(q) }
                if !hubs.isEmpty {
                    Section("Workstation Hubs") {
                        ForEach(hubs) { hub in
                            Button {
                                appState.selectedHub = hub
                                dismiss()
                            } label: {
                                Label(hub.fullTitle, systemImage: hub.sfSymbol)
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                }

                let places = SoutheastMichiganPresets.communities.filter { !q.isEmpty && ($0.name.localizedCaseInsensitiveContains(q) || ($0.county?.localizedCaseInsensitiveContains(q) ?? false)) }
                if !places.isEmpty {
                    Section("Southeast Michigan Locations") {
                        ForEach(places) { loc in
                            Button {
                                appState.selectLocation(loc)
                                appState.selectedHub = .commandCenter
                                dismiss()
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(loc.name).foregroundStyle(.primary)
                                    Text(loc.subtitle).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                let articles = library.articles.filter { !q.isEmpty && ($0.title.localizedCaseInsensitiveContains(q) || $0.summary.localizedCaseInsensitiveContains(q)) }
                if !articles.isEmpty {
                    Section("Meteorology Articles") {
                        ForEach(articles) { art in
                            Button {
                                appState.selectedHub = .referenceLibrary
                                dismiss()
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(art.title).foregroundStyle(.primary)
                                    Text(art.category).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                let glossary = library.glossary.filter { !q.isEmpty && ($0.term.localizedCaseInsensitiveContains(q) || ($0.abbreviation?.localizedCaseInsensitiveContains(q) ?? false)) }
                if !glossary.isEmpty {
                    Section("Glossary Terms") {
                        ForEach(glossary.prefix(8)) { g in
                            VStack(alignment: .leading) {
                                Text("\(g.term)\(g.abbreviation.map { " (\($0))" } ?? "")").font(.subheadline.weight(.semibold))
                                Text(g.definition).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                let sames = radio.sameCodes.filter { !q.isEmpty && ($0.countyName.localizedCaseInsensitiveContains(q) || $0.code.contains(q)) }
                if !sames.isEmpty {
                    Section("NOAA SAME Codes") {
                        ForEach(sames.prefix(8)) { entry in
                            Button {
                                appState.selectedHub = .weatherRadio
                                dismiss()
                            } label: {
                                HStack {
                                    Text("\(entry.countyName), \(entry.state)").foregroundStyle(.primary)
                                    Spacer()
                                    Text(entry.code).font(.caption.monospaced()).foregroundStyle(StormTheme.accentCyan)
                                }
                            }
                        }
                    }
                }

                let obsHits = observations.filter { !q.isEmpty && ($0.locationName.localizedCaseInsensitiveContains(q) || $0.phenomenonRaw.localizedCaseInsensitiveContains(q) || $0.notes.localizedCaseInsensitiveContains(q)) }
                if !obsHits.isEmpty {
                    Section("Logged Observations") {
                        ForEach(obsHits.prefix(6), id: \.id) { rec in
                            Button {
                                appState.selectedHub = .observations
                                dismiss()
                            } label: {
                                VStack(alignment: .leading) {
                                    Text("\(rec.phenomenonRaw) — \(rec.locationName)").foregroundStyle(.primary)
                                    Text(StormDateFormatters.monthDayTime(from: rec.observedAt)).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Search locations, hubs, SAME, glossary…")
            .navigationTitle("Global Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
