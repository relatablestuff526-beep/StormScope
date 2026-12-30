import SwiftUI

/// High-density telemetry readout card with tabular monospaced numerals and subtle metadata.
public struct MetricTile: View {
    @Environment(\.colorScheme) private var colorScheme
    public let title: String
    public let value: String
    public var subtitle: String? = nil
    public let icon: String
    public var accent: Color = StormTheme.accentBlue
    public var origin: DataSourceOrigin? = nil

    public init(
        title: String,
        value: String,
        subtitle: String? = nil,
        icon: String,
        accent: Color = StormTheme.accentBlue,
        origin: DataSourceOrigin? = nil
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.icon = icon
        self.accent = accent
        self.origin = origin
    }

    public var body: some View {
        GlassCard(padding: 12, cornerRadius: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: icon)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accent)
                    Text(title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(StormTheme.secondaryText(for: colorScheme))
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    if let origin {
                        Circle()
                            .fill(StormTheme.color(for: origin))
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                    }
                }
                Text(value)
                    .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(StormTheme.secondaryText(for: colorScheme))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(value)\(subtitle.map { ", \($0)" } ?? "")")
    }
}
