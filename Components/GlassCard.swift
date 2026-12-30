import SwiftUI

/// Translucent workstation card with subtle hairline atmospheric border.
public struct GlassCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    private let padding: CGFloat
    private let cornerRadius: CGFloat
    private let accentBorder: Color?
    @ViewBuilder private let content: () -> Content

    public init(
        padding: CGFloat = 14,
        cornerRadius: CGFloat = StormTheme.cardCornerRadius,
        accentBorder: Color? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.accentBorder = accentBorder
        self.content = content
    }

    public var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(StormTheme.cardFill(for: colorScheme))
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(accentBorder ?? StormTheme.cardBorder(for: colorScheme), lineWidth: accentBorder != nil ? 1.25 : 0.8)
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.06), radius: 10, x: 0, y: 4)
    }
}

/// Consistent section header row inside cards and scrollable hubs.
public struct SectionHeaderRow: View {
    @Environment(\.colorScheme) private var colorScheme
    public let title: String
    public let icon: String
    public var trailingText: String? = nil
    public var accent: Color = StormTheme.accentBlue

    public init(title: String, icon: String, trailingText: String? = nil, accent: Color = StormTheme.accentBlue) {
        self.title = title
        self.icon = icon
        self.trailingText = trailingText
        self.accent = accent
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(accent)
                .frame(width: 18)
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .tracking(0.7)
                .foregroundStyle(StormTheme.secondaryText(for: colorScheme))
            Spacer()
            if let trailingText {
                Text(trailingText)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(StormTheme.secondaryText(for: colorScheme))
            }
        }
        .accessibilityElement(children: .combine)
    }
}
