import Foundation

public enum ReferenceDiagramType: String, Codable, Hashable, Sendable {
    case atmosphericLayers
    case weatherFronts
    case supercellStructure
    case cloudAltitudes
    case radarBeamCurvature
    case tropicalCyclone
    case none
}

public struct EncyclopediaArticle: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let category: String
    public let readMinutes: Int
    public let sfSymbol: String
    public let summary: String
    public let diagram: ReferenceDiagramType
    public let sections: [ArticleSection]
    public let keyTakeaways: [String]
}

public struct ArticleSection: Identifiable, Codable, Hashable, Sendable {
    public var id: String { heading }
    public let heading: String
    public let body: String
}

public struct GlossaryTerm: Identifiable, Codable, Hashable, Sendable {
    public var id: String { term }
    public let term: String
    public let abbreviation: String?
    public let symbol: String?
    public let category: String
    public let definition: String
}

public struct ReferenceLibraryBundle: Codable, Hashable, Sendable {
    public let articles: [EncyclopediaArticle]
    public let glossary: [GlossaryTerm]
}
