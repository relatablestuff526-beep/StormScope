import SwiftUI

/// Explicit provenance badge showing Live / Cached / Estimated / Unavailable / Offline status.
public struct DataOriginBadge: View {
    public let origin: DataSourceOrigin
    public var customLabel: String? = nil

    public init(origin: DataSourceOrigin, customLabel: String? = nil) {
        self.origin = origin
        self.customLabel = customLabel
    }

    public var body: some View {
        let color = StormTheme.color(for: origin)
        HStack(spacing: 4) {
            Image(systemName: origin.symbolName)
                .font(.system(size: 9, weight: .bold))
            Text(customLabel ?? origin.shortLabel)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(0.4)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(color.opacity(0.14), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.35), lineWidth: 0.7))
        .accessibilityLabel("Data status: \(customLabel ?? origin.rawValue)")
    }
}

public struct FreshnessBar: View {
    @Environment(\.colorScheme) private var colorScheme
    public let metadata: FreshnessMetadata

    public init(metadata: FreshnessMetadata) {
        self.metadata = metadata
    }

    public var body: some View {
        HStack(spacing: 8) {
            DataOriginBadge(
                origin: metadata.origin,
                customLabel: metadata.origin == .live && metadata.isStale() ? "STALE" : metadata.origin.shortLabel
            )
            Text(metadata.sourceName)
                .font(.caption2.weight(.medium))
                .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                .lineLimit(1)
            Spacer()
            Text(metadata.ageDescription())
                .font(.caption2.monospacedDigit())
                .foregroundStyle(StormTheme.secondaryText(for: colorScheme))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(StormTheme.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

public struct SeverityPill: View {
    public let severity: AlertSeverity

    public init(severity: AlertSeverity) {
        self.severity = severity
    }

    public var body: some View {
        let color = StormTheme.color(for: severity)
        Text(severity.rawValue.uppercased())
            .font(.system(size: 10, weight: .heavy, design: .rounded))
            .tracking(0.4)
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color, in: Capsule())
            .accessibilityLabel("Severity: \(severity.rawValue)")
    }
}
