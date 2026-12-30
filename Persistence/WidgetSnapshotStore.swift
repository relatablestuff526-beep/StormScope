import Foundation

/// Persists WidgetWeatherSnapshot to an App Group container when configured,
/// gracefully falling back to standard UserDefaults when unsigned / Simulator without App Group capability.
public enum WidgetSnapshotStore {
    public static func save(_ snapshot: WidgetWeatherSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }

        if let sharedDefaults = UserDefaults(suiteName: StormScopeSharedConstants.appGroupID) {
            sharedDefaults.set(data, forKey: StormScopeSharedConstants.widgetSnapshotKey)
        }
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: StormScopeSharedConstants.appGroupID) {
            let fileURL = groupURL.appendingPathComponent(StormScopeSharedConstants.widgetSnapshotFilename)
            try? data.write(to: fileURL, options: .atomic)
        }
        UserDefaults.standard.set(data, forKey: StormScopeSharedConstants.widgetSnapshotKey)
    }

    public static func load() -> WidgetWeatherSnapshot {
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: StormScopeSharedConstants.appGroupID) {
            let fileURL = groupURL.appendingPathComponent(StormScopeSharedConstants.widgetSnapshotFilename)
            if let data = try? Data(contentsOf: fileURL),
               let decoded = try? JSONDecoder().decode(WidgetWeatherSnapshot.self, from: data) {
                return decoded
            }
        }
        if let sharedDefaults = UserDefaults(suiteName: StormScopeSharedConstants.appGroupID),
           let data = sharedDefaults.data(forKey: StormScopeSharedConstants.widgetSnapshotKey),
           let decoded = try? JSONDecoder().decode(WidgetWeatherSnapshot.self, from: data) {
            return decoded
        }
        if let data = UserDefaults.standard.data(forKey: StormScopeSharedConstants.widgetSnapshotKey),
           let decoded = try? JSONDecoder().decode(WidgetWeatherSnapshot.self, from: data) {
            return decoded
        }
        return .placeholder
    }
}
