import SwiftUI
import SwiftData

/// Hub Nine: Offline Meteorology Encyclopedia & Searchable Glossary with Favorites and History.
public struct ReferenceLibraryView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Query private var bookmarks: [ArticleBookmarkRecord]

    @State private var library = OfflineReferenceLoader.loadReferenceLibrary()
    @State private var searchText = ""
    @State private var selectedTab = 0 // 0 = Articles, 1 = Glossary, 2 = Favorites/Recent
    @State private var selectedArticle: EncyclopediaArticle?

    public init() {}

    private var favoriteIDs: Set<String> {
        Set(bookmarks.filter(\.isFavorite).map(\.articleID))
    }

    private var recentIDs: [String] {
        bookmarks
            .filter { $0.lastViewedAt != nil }
            .sorted { ($0.lastViewedAt ?? .distantPast) > ($1.lastViewedAt ?? .distantPast) }
            .map(\.articleID)
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                HStack {
                    TextField("Search 22 articles & 57 glossary terms…", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                    DataOriginBadge(origin: .offlineBundle)
                }

                Picker("Section", selection: $selectedTab) {
                    Text("Articles (\(library.articles.count))").tag(0)
                    Text("Glossary (\(library.glossary.count))").tag(1)
                    Text("Saved").tag(2)
                }
                .pickerStyle(.segmented)

                switch selectedTab {
                case 0: articlesList(library.articles)
                case 1: glossaryList
                default: savedAndRecentSection
                }
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .sheet(item: $selectedArticle) { article in
            ArticleDetailView(
                article: article,
                isFavorite: favoriteIDs.contains(article.id),
                onToggleFavorite: { toggleFavorite(article.id) }
            )
            .onAppear { markViewed(article.id) }
        }
    }

    private func articlesList(_ list: [EncyclopediaArticle]) -> some View {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = list.filter {
            q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) || $0.category.localizedCaseInsensitiveContains(q) || $0.summary.localizedCaseInsensitiveContains(q)
        }
        return ForEach(filtered) { art in
            Button {
                StormHaptics.selection()
                selectedArticle = art
            } label: {
                GlassCard(padding: 13) {
                    HStack(spacing: 12) {
                        Image(systemName: art.sfSymbol)
                            .font(.title3)
                            .foregroundStyle(StormTheme.accentBlue)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(art.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                                if favoriteIDs.contains(art.id) {
                                    Image(systemName: "star.fill")
                                        .font(.caption2)
                                        .foregroundStyle(StormTheme.accentAmber)
                                }
                            }
                            Text(art.summary)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                            Text("\(art.category) · \(art.readMinutes) min read")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(StormTheme.accentCyan)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var glossaryList: some View {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = library.glossary.filter {
            q.isEmpty || $0.term.localizedCaseInsensitiveContains(q) || ($0.abbreviation?.localizedCaseInsensitiveContains(q) ?? false) || $0.definition.localizedCaseInsensitiveContains(q)
        }
        return ForEach(filtered) { entry in
            GlassCard(padding: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(entry.term).font(.subheadline.weight(.bold))
                        if let abbr = entry.abbreviation {
                            Text("(\(abbr))").font(.caption.weight(.bold).monospaced()).foregroundStyle(StormTheme.accentCyan)
                        }
                        Spacer()
                        if let sym = entry.symbol {
                            Text(sym).font(.caption2.monospaced()).foregroundStyle(.secondary)
                        }
                    }
                    Text(entry.definition).font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private var savedAndRecentSection: some View {
        let favs = library.articles.filter { favoriteIDs.contains($0.id) }
        let recents = recentIDs.compactMap { id in library.articles.first(where: { $0.id == id }) }
        if favs.isEmpty && recents.isEmpty {
            StormEmptyStateView(icon: "bookmark.fill", title: "No Saved Articles Yet", message: "Tap any encyclopedia article and star it to bookmark for quick offline study.")
        } else {
            if !favs.isEmpty {
                SectionHeaderRow(title: "Favorites", icon: "star.fill", accent: StormTheme.accentAmber)
                articlesList(favs)
            }
            if !recents.isEmpty {
                SectionHeaderRow(title: "Recently Viewed", icon: "clock.fill")
                articlesList(recents)
            }
        }
    }

    private func toggleFavorite(_ id: String) {
        if let existing = bookmarks.first(where: { $0.articleID == id }) {
            existing.isFavorite.toggle()
        } else {
            modelContext.insert(ArticleBookmarkRecord(articleID: id, isFavorite: true, lastViewedAt: Date()))
        }
        try? modelContext.save()
    }

    private func markViewed(_ id: String) {
        if let existing = bookmarks.first(where: { $0.articleID == id }) {
            existing.lastViewedAt = Date()
        } else {
            modelContext.insert(ArticleBookmarkRecord(articleID: id, isFavorite: false, lastViewedAt: Date()))
        }
        try? modelContext.save()
    }
}

public struct ArticleDetailView: View {
    @Environment(\.dismiss) private var dismiss
    public let article: EncyclopediaArticle
    public let isFavorite: Bool
    public let onToggleFavorite: () -> Void

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    GlassCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: article.sfSymbol).font(.title2).foregroundStyle(StormTheme.accentBlue)
                                Text(article.category.uppercased()).font(.caption2.weight(.bold)).foregroundStyle(StormTheme.accentCyan)
                                Spacer()
                                Text("\(article.readMinutes) min").font(.caption2).foregroundStyle(.secondary)
                            }
                            Text(article.title).font(.title2.weight(.bold))
                            Text(article.summary).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }

                    if article.diagram != .none {
                        MeteorologyDiagramView(type: article.diagram)
                    }

                    ForEach(article.sections) { sec in
                        GlassCard(padding: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(sec.heading).font(.headline).foregroundStyle(StormTheme.accentBlue)
                                Text(sec.body).font(.body)
                            }
                        }
                    }

                    GlassCard(padding: 14, accentBorder: StormTheme.accentEmerald.opacity(0.5)) {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionHeaderRow(title: "Key Takeaways", icon: "checkmark.seal.fill", accent: StormTheme.accentEmerald)
                            ForEach(article.keyTakeaways, id: \.self) { t in
                                HStack(alignment: .top, spacing: 6) {
                                    Text("•").foregroundStyle(StormTheme.accentEmerald)
                                    Text(t).font(.subheadline)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: onToggleFavorite) {
                        Image(systemName: isFavorite ? "star.fill" : "star")
                            .foregroundStyle(isFavorite ? StormTheme.accentAmber : .primary)
                    }
                }
            }
        }
    }
}
