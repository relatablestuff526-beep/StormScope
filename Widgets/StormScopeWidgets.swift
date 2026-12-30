import WidgetKit
import SwiftUI
#if canImport(ActivityKit)
import ActivityKit
#endif

public struct StormScopeEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetWeatherSnapshot
}

public struct StormScopeTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> StormScopeEntry {
        StormScopeEntry(date: Date(), snapshot: .placeholder)
    }

    public func getSnapshot(in context: Context, completion: @escaping (StormScopeEntry) -> Void) {
        completion(StormScopeEntry(date: Date(), snapshot: WidgetSnapshotStore.load()))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<StormScopeEntry>) -> Void) {
        let entry = StormScopeEntry(date: Date(), snapshot: WidgetSnapshotStore.load())
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

public struct StormScopeConditionsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    public let entry: StormScopeEntry

    private var prefs: UnitPreferences { UnitPreferences.preset(entry.snapshot.preferredUnitSystem) }

    public var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: entry.snapshot.condition.sfSymbol(isDaytime: entry.snapshot.isDaytime))
                        .font(.caption)
                    Text(StormUnitConverter.formatTemperature(entry.snapshot.temperatureC, prefs: prefs, includeUnit: false))
                        .font(.system(.headline, design: .rounded).weight(.bold).monospacedDigit())
                }
            }
            .widgetURL(URL(string: "stormscope://command"))

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.snapshot.locationName)
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(StormUnitConverter.formatTemperature(entry.snapshot.temperatureC, prefs: prefs))
                        .font(.headline.monospacedDigit())
                    Text(entry.snapshot.conditionText)
                        .font(.caption2)
                        .lineLimit(1)
                }
                if entry.snapshot.activeAlertCount > 0, let top = entry.snapshot.topAlertEvent {
                    Text("⚠ \(top)")
                        .font(.system(size: 10, weight: .bold))
                        .lineLimit(1)
                } else {
                    Text("Wind \(StormUnitConverter.formatWind(entry.snapshot.windSpeedMs, prefs: prefs))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .widgetURL(URL(string: entry.snapshot.activeAlertCount > 0 ? "stormscope://severe" : "stormscope://command"))

        case .accessoryInline:
            Text("\(entry.snapshot.locationName) \(StormUnitConverter.formatTemperature(entry.snapshot.temperatureC, prefs: prefs)) · \(entry.snapshot.conditionText)")

        case .systemSmall:
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(entry.snapshot.locationName)
                        .font(.caption2.weight(.bold))
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: entry.snapshot.condition.sfSymbol(isDaytime: entry.snapshot.isDaytime))
                        .symbolRenderingMode(.multicolor)
                }
                Text(StormUnitConverter.formatTemperature(entry.snapshot.temperatureC, prefs: prefs, includeUnit: false))
                    .font(.system(size: 40, weight: .thin, design: .rounded).monospacedDigit())
                Text(entry.snapshot.conditionText)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                Spacer()
                if entry.snapshot.activeAlertCount > 0, let ev = entry.snapshot.topAlertEvent {
                    Text("⚠ \(ev)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                } else {
                    Text("\(entry.snapshot.origin.shortLabel) · \(StormDateFormatters.shortTime(from: entry.snapshot.updatedAt))")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.white)
            .containerBackground(
                LinearGradient(colors: [Color(red: 0.03, green: 0.08, blue: 0.17), Color(red: 0.06, green: 0.15, blue: 0.28)], startPoint: .topLeading, endPoint: .bottomTrailing),
                for: .widget
            )
            .widgetURL(URL(string: "stormscope://command"))

        default: // systemMedium / systemLarge
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(entry.snapshot.locationName), \(entry.snapshot.stateCode)")
                            .font(.subheadline.weight(.bold))
                        Text(entry.snapshot.conditionText)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    Spacer()
                    Image(systemName: entry.snapshot.condition.sfSymbol(isDaytime: entry.snapshot.isDaytime))
                        .font(.title)
                        .symbolRenderingMode(.multicolor)
                    Text(StormUnitConverter.formatTemperature(entry.snapshot.temperatureC, prefs: prefs))
                        .font(.system(size: 32, weight: .thin, design: .rounded).monospacedDigit())
                }

                HStack(spacing: 12) {
                    stat("Wind", StormUnitConverter.formatWind(entry.snapshot.windSpeedMs, prefs: prefs))
                    stat("Pressure", StormUnitConverter.formatPressure(entry.snapshot.pressureHPa, prefs: prefs))
                    stat("Humidity", entry.snapshot.humidityPercent.map { String(format: "%.0f%%", $0) } ?? "--")
                    stat("Precip", entry.snapshot.precipitationProbabilityPercent.map { String(format: "%.0f%%", $0) } ?? "--")
                }

                Spacer()

                HStack {
                    if entry.snapshot.activeAlertCount > 0, let top = entry.snapshot.topAlertEvent {
                        Text("⚠ \(entry.snapshot.activeAlertCount) Alert: \(top)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.orange)
                            .lineLimit(1)
                    } else {
                        Text("No Active Official Alerts")
                            .font(.caption2)
                            .foregroundStyle(.green)
                    }
                    Spacer()
                    Text("\(entry.snapshot.origin.shortLabel) · \(StormDateFormatters.shortTime(from: entry.snapshot.updatedAt))")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
            .foregroundStyle(.white)
            .containerBackground(
                LinearGradient(colors: [Color(red: 0.03, green: 0.08, blue: 0.17), Color(red: 0.06, green: 0.15, blue: 0.28)], startPoint: .topLeading, endPoint: .bottomTrailing),
                for: .widget
            )
            .widgetURL(URL(string: "stormscope://command"))
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 9)).foregroundStyle(.white.opacity(0.65))
            Text(value).font(.caption2.weight(.bold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public struct StormScopeConditionsWidget: Widget {
    public let kind = "StormScopeConditionsWidget"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StormScopeTimelineProvider()) { entry in
            StormScopeConditionsWidgetView(entry: entry)
        }
        .configurationDisplayName("StormScope Weather")
        .description("Live or cached current conditions, wind, pressure, and active NWS alert status.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

#if canImport(ActivityKit) && os(iOS)
public struct StormScopeAlertLiveActivity: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        ActivityConfiguration(for: StormScopeActivityAttributes.self) { context in
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.eventType)
                        .font(.headline.weight(.bold))
                    Text("\(context.attributes.locationName) · \(context.state.areaSummary)")
                        .font(.caption2)
                        .lineLimit(2)
                }
                Spacer()
                if let exp = context.state.expiresAt {
                    Text(exp, style: .relative)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.orange)
                }
            }
            .padding()
            .activityBackgroundTint(Color(red: 0.08, green: 0.12, blue: 0.22))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.eventType)
                        .font(.caption.weight(.bold))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.severityRaw.uppercased())
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.headline)
                        .font(.caption2)
                        .lineLimit(2)
                }
            } compactLeading: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            } compactTrailing: {
                Text(context.state.severityRaw.prefix(3).uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.orange)
            } minimal: {
                Image(systemName: "bolt.trianglebadge.exclamationmark.fill")
                    .foregroundStyle(.orange)
            }
        }
    }
}
#endif

@main
struct StormScopeWidgetBundle: WidgetBundle {
    var body: some Widget {
        StormScopeConditionsWidget()
        #if canImport(ActivityKit) && os(iOS)
        StormScopeAlertLiveActivity()
        #endif
    }
}
