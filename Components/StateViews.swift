import SwiftUI

public struct StormLoadingView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let message: String
    @State private var pulse = false

    public init(_ message: String = "Loading meteorological data…") {
        self.message = message
    }

    public var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(StormTheme.accentBlue.opacity(0.25), lineWidth: 2)
                    .frame(width: 64, height: 64)
                    .scaleEffect(pulse ? 1.35 : 0.85)
                    .opacity(pulse ? 0.0 : 0.8)
                Circle()
                    .stroke(StormTheme.accentCyan.opacity(0.4), lineWidth: 2)
                    .frame(width: 44, height: 44)
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(StormTheme.accentBlue)
            }
            Text(message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(StormTheme.secondaryText(for: colorScheme))
        }
        .frame(maxWidth: .infinity, minHeight: 160)
        .onAppear {
            withAnimation(.easeOut(duration: 1.5).repeatForever(autoreverses: false)) {
                pulse = true
            }
        }
    }
}

public struct StormEmptyStateView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let icon: String
    public let title: String
    public let message: String
    public var actionTitle: String? = nil
    public var action: (() -> Void)? = nil

    public init(icon: String, title: String, message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        GlassCard(padding: 20) {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(StormTheme.accentBlue)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                    .multilineTextAlignment(.center)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(StormTheme.secondaryText(for: colorScheme))
                    .multilineTextAlignment(.center)
                if let actionTitle, let action {
                    Button(action: action) {
                        Text(actionTitle)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(StormTheme.accentBlue)
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

public struct StormErrorBanner: View {
    public let error: StormScopeError
    public var retryAction: (() -> Void)? = nil

    public init(error: StormScopeError, retryAction: (() -> Void)? = nil) {
        self.error = error
        self.retryAction = retryAction
    }

    public var body: some View {
        GlassCard(padding: 12, accentBorder: StormTheme.accentAmber.opacity(0.6)) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(StormTheme.accentAmber)
                VStack(alignment: .leading, spacing: 3) {
                    Text(error.errorDescription ?? "Data error")
                        .font(.caption.weight(.semibold))
                    if let rec = error.recoverySuggestion {
                        Text(rec)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let retryAction {
                    Button("Retry", action: retryAction)
                        .font(.caption.weight(.bold))
                        .buttonStyle(.bordered)
                        .tint(StormTheme.accentAmber)
                }
            }
        }
    }
}

public struct DisclaimerBanner: View {
    @Environment(\.colorScheme) private var colorScheme
    public let text: String
    public var icon: String = "shield.lefthalf.filled"
    public var tint: Color = StormTheme.accentAmber

    public init(text: String, icon: String = "shield.lefthalf.filled", tint: Color = StormTheme.accentAmber) {
        self.text = text
        self.icon = icon
        self.tint = tint
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .padding(.top, 1)
            Text(text)
                .font(.caption2)
                .foregroundStyle(StormTheme.secondaryText(for: colorScheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 0.7)
        )
    }
}
