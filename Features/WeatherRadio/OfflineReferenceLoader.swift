import Foundation

/// Offline loader for bundled radio_reference.json and encyclopedia.json datasets.
public enum OfflineReferenceLoader {
    public static func loadRadioReference() -> RadioReferenceBundle {
        if let url = Bundle.main.url(forResource: "radio_reference", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(RadioReferenceBundle.self, from: data) {
            return decoded
        }
        return RadioReferenceBundle(
            frequencies: [
                NOAAFrequency(channel: 1, frequencyMHz: "162.400", notes: "Standard NWR channel", exampleMichiganTransmitters: "WXL60"),
                NOAAFrequency(channel: 2, frequencyMHz: "162.425", notes: "Standard NWR channel", exampleMichiganTransmitters: "Regional"),
                NOAAFrequency(channel: 3, frequencyMHz: "162.450", notes: "Standard NWR channel", exampleMichiganTransmitters: "Regional"),
                NOAAFrequency(channel: 4, frequencyMHz: "162.475", notes: "Standard NWR channel", exampleMichiganTransmitters: "WNG572"),
                NOAAFrequency(channel: 5, frequencyMHz: "162.500", notes: "Standard NWR channel", exampleMichiganTransmitters: "WXL51"),
                NOAAFrequency(channel: 6, frequencyMHz: "162.525", notes: "Standard NWR channel", exampleMichiganTransmitters: "WNG647"),
                NOAAFrequency(channel: 7, frequencyMHz: "162.550", notes: "Primary Detroit NWR channel", exampleMichiganTransmitters: "KEC63 (Detroit/Southfield)")
            ],
            sameCodes: [],
            easCodes: [],
            nwsOffices: [],
            terminology: [],
            preparedness: []
        )
    }

    public static func loadReferenceLibrary() -> ReferenceLibraryBundle {
        if let url = Bundle.main.url(forResource: "encyclopedia", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(ReferenceLibraryBundle.self, from: data) {
            return decoded
        }
        return ReferenceLibraryBundle(articles: [], glossary: [])
    }
}
