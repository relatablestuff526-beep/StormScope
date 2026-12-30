import SwiftUI

/// Hub Eight: Offline NOAA Weather Radio, SAME/EAS, WEA, NWS Office Directory & Preparedness Reference.
public struct WeatherRadioView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var bundle = OfflineReferenceLoader.loadRadioReference()
    @State private var searchText = ""
    @State private var selectedSection: RadioSection = .frequencies

    public enum RadioSection: String, CaseIterable, Identifiable {
        case frequencies = "NWR"
        case same = "SAME"
        case eas = "EAS"
        case offices = "WFOs"
        case terms = "Terms"
        case prep = "Prep"
        public var id: String { rawValue }
    }

    public init() {}

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                DisclaimerBanner(text: StormConstants.radioHardwareDisclaimer, icon: "radio.fill", tint: StormTheme.accentBlue)

                HStack {
                    TextField("Search frequencies, SAME, EAS, WFOs…", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                    DataOriginBadge(origin: .offlineBundle)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(RadioSection.allCases) { sec in
                            let selected = selectedSection == sec
                            Button {
                                StormHaptics.selection()
                                selectedSection = sec
                            } label: {
                                Text(sec.rawValue)
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .foregroundStyle(selected ? .white : StormTheme.primaryText(for: colorScheme))
                                    .background(selected ? StormTheme.accentBlue : StormTheme.cardFill(for: colorScheme), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                sectionContent
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
    }

    private func matches(_ text: String) -> Bool {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return q.isEmpty || text.localizedCaseInsensitiveContains(q)
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch selectedSection {
        case .frequencies:
            ForEach(bundle.frequencies.filter { matches("\($0.frequencyMHz) \($0.notes) \($0.exampleMichiganTransmitters)") }) { freq in
                GlassCard(padding: 13) {
                    HStack(spacing: 12) {
                        VStack {
                            Text("WX\(freq.channel)")
                                .font(.caption2.weight(.heavy))
                                .foregroundStyle(StormTheme.accentBlue)
                            Text("\(freq.frequencyMHz)")
                                .font(.headline.weight(.bold).monospacedDigit())
                            Text("MHz")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                        .frame(width: 72)
                        .padding(.vertical, 6)
                        .background(StormTheme.accentBlue.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(freq.notes).font(.caption.weight(.semibold))
                            Text(freq.exampleMichiganTransmitters)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
            }

        case .same:
            ForEach(bundle.sameCodes.filter { matches("\($0.code) \($0.countyName) \($0.state) \($0.wfo)") }) { entry in
                GlassCard(padding: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(entry.countyName), \(entry.state)")
                                .font(.subheadline.weight(.bold))
                            Text("WFO \(entry.wfo) · \(entry.recommendedFrequencyMHz)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(entry.code)
                            .font(.headline.weight(.heavy).monospaced())
                            .foregroundStyle(StormTheme.accentCyan)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(StormTheme.accentCyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

        case .eas:
            ForEach(bundle.easCodes.filter { matches("\($0.code) \($0.name) \($0.category) \($0.description)") }) { eas in
                GlassCard(padding: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        Text(eas.code)
                            .font(.subheadline.weight(.heavy).monospaced())
                            .foregroundStyle(StormTheme.accentAmber)
                            .frame(width: 48)
                            .padding(.vertical, 6)
                            .background(StormTheme.accentAmber.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(eas.name).font(.subheadline.weight(.bold))
                                Spacer()
                                Text(eas.category).font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                            }
                            Text(eas.description).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }

        case .offices:
            ForEach(bundle.nwsOffices.filter { matches("\($0.code) \($0.name) \($0.cityState) \($0.coverageSummary)") }) { office in
                GlassCard(padding: 13) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("NWS \(office.name) (\(office.code))")
                                .font(.subheadline.weight(.bold))
                            Spacer()
                            if let url = URL(string: office.website) {
                                Link("Site", destination: url)
                                    .font(.caption2.weight(.bold))
                            }
                        }
                        Text("\(office.cityState) · \(office.phone)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(StormTheme.accentBlue)
                        Text(office.coverageSummary)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

        case .terms:
            ForEach(bundle.terminology.filter { matches("\($0.term) \($0.category) \($0.definition)") }) { t in
                GlassCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(t.term).font(.subheadline.weight(.bold))
                            Spacer()
                            Text(t.category).font(.caption2).foregroundStyle(StormTheme.accentCyan)
                        }
                        Text(t.definition).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }

        case .prep:
            ForEach(bundle.preparedness.filter { matches("\($0.title) \($0.summary) \($0.actionSteps.joined(separator: " "))") }) { guide in
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionHeaderRow(title: guide.title, icon: guide.sfSymbol, accent: StormTheme.accentEmerald)
                        Text(guide.summary).font(.caption.weight(.semibold))
                        ForEach(guide.actionSteps, id: \.self) { step in
                            HStack(alignment: .top, spacing: 6) {
                                Text("•").foregroundStyle(StormTheme.accentEmerald)
                                Text(step).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }
}
