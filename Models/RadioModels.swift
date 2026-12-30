import Foundation

public struct RadioReferenceBundle: Codable, Hashable, Sendable {
    public let frequencies: [NOAAFrequency]
    public let sameCodes: [SAMECodeEntry]
    public let easCodes: [EASEventCode]
    public let nwsOffices: [NWSOfficeEntry]
    public let terminology: [TerminologyEntry]
    public let preparedness: [PreparednessGuide]
}

public struct NOAAFrequency: Identifiable, Codable, Hashable, Sendable {
    public var id: Int { channel }
    public let channel: Int
    public let frequencyMHz: String
    public let notes: String
    public let exampleMichiganTransmitters: String
}

public struct SAMECodeEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: String { code }
    public let code: String
    public let countyName: String
    public let state: String
    public let wfo: String
    public let recommendedFrequencyMHz: String
}

public struct EASEventCode: Identifiable, Codable, Hashable, Sendable {
    public var id: String { code }
    public let code: String
    public let name: String
    public let category: String
    public let description: String
}

public struct NWSOfficeEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: String { code }
    public let code: String
    public let name: String
    public let cityState: String
    public let phone: String
    public let coverageSummary: String
    public let website: String
}

public struct TerminologyEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: String { term }
    public let term: String
    public let category: String
    public let definition: String
}

public struct PreparednessGuide: Identifiable, Codable, Hashable, Sendable {
    public var id: String { title }
    public let title: String
    public let sfSymbol: String
    public let summary: String
    public let actionSteps: [String]
}
