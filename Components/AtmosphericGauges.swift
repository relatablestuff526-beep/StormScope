import SwiftUI

/// Custom CoreGraphics / Canvas wind rose displaying wind direction from which wind blows + speed/gusts.
public struct WindCompassView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let directionDeg: Double?
    public let speedText: String
    public var gustText: String? = nil

    public init(directionDeg: Double?, speedText: String, gustText: String? = nil) {
        self.directionDeg = directionDeg
        self.speedText = speedText
        self.gustText = gustText
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(StormTheme.cardBorder(for: colorScheme), lineWidth: 2)
            ForEach(0..<12, id: \.self) { idx in
                Rectangle()
                    .fill(idx % 3 == 0 ? StormTheme.accentBlue.opacity(0.75) : StormTheme.secondaryText(for: colorScheme).opacity(0.35))
                    .frame(width: idx % 3 == 0 ? 2 : 1, height: idx % 3 == 0 ? 8 : 5)
                    .offset(y: -40)
                    .rotationEffect(.degrees(Double(idx) * 30))
            }
            Text("N").font(.system(size: 9, weight: .bold)).foregroundStyle(StormTheme.accentBlue).offset(y: -30)
            Text("S").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary).offset(y: 30)
            Text("E").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary).offset(x: 30)
            Text("W").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary).offset(x: -30)

            if let dir = directionDeg {
                Image(systemName: "location.north.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(StormTheme.accentCyan)
                    .offset(y: -44)
                    .rotationEffect(.degrees(dir))
            }

            VStack(spacing: 1) {
                Text(StormUnitConverter.cardinalDirection(fromDegrees: directionDeg))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(StormTheme.accentBlue)
                Text(speedText)
                    .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                if let gustText {
                    Text("G \(gustText)")
                        .font(.system(size: 8, weight: .medium).monospacedDigit())
                        .foregroundStyle(StormTheme.accentAmber)
                }
            }
        }
        .frame(width: 98, height: 98)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Wind from \(StormUnitConverter.cardinalDirection(fromDegrees: directionDeg)) at \(speedText)\(gustText.map { ", gusting \($0)" } ?? "")")
    }
}

/// Custom arc barometric pressure dial spanning 960–1050 hPa.
public struct PressureGaugeView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let pressureHPa: Double?
    public let formattedValue: String
    public let trendHPa3h: Double?

    public init(pressureHPa: Double?, formattedValue: String, trendHPa3h: Double? = nil) {
        self.pressureHPa = pressureHPa
        self.formattedValue = formattedValue
        self.trendHPa3h = trendHPa3h
    }

    private var normalizedProgress: Double {
        guard let p = pressureHPa else { return 0.5 }
        return max(0, min(1, (p - 960.0) / 90.0))
    }

    private var trendSymbol: String {
        guard let d = trendHPa3h else { return "arrow.right" }
        if d > 0.5 { return "arrow.up.right" }
        if d < -0.5 { return "arrow.down.right" }
        return "arrow.right"
    }

    public var body: some View {
        ZStack {
            Circle()
                .trim(from: 0.15, to: 0.85)
                .stroke(StormTheme.subtleFill(for: colorScheme), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(90))
            Circle()
                .trim(from: 0.15, to: 0.15 + 0.70 * normalizedProgress)
                .stroke(
                    LinearGradient(colors: [StormTheme.accentViolet, StormTheme.accentBlue, StormTheme.accentCyan], startPoint: .leading, endPoint: .trailing),
                    style: StrokeStyle(lineWidth: 7, lineCap: .round)
                )
                .rotationEffect(.degrees(90))

            VStack(spacing: 1) {
                Image(systemName: trendSymbol)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(StormTheme.accentCyan)
                Text(formattedValue)
                    .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                Text(MeteorologyCalculations.pressureTrendLabel(deltaHPaOver3Hours: trendHPa3h))
                    .font(.system(size: 8))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
        }
        .frame(width: 98, height: 98)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Barometric pressure \(formattedValue), \(MeteorologyCalculations.pressureTrendLabel(deltaHPaOver3Hours: trendHPa3h))")
    }
}

/// Custom Canvas moon disk rendering illuminated phase fraction.
public struct MoonPhaseView: View {
    public let phase: Double // 0..1

    public init(phase: Double) {
        self.phase = phase
    }

    public var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let r = min(rect.width, rect.height) / 2

            // Dark lunar body
            context.fill(Path(ellipseIn: rect), with: .color(Color(hex: "#1E293B")))

            // Lit hemisphere approximation using phase angle
            let isWaxing = phase <= 0.5
            let angle = phase * 2 * .pi
            let terminatorX = cos(angle) * r

            var litPath = Path()
            litPath.addArc(center: center, radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: !isWaxing)
            litPath.addCurve(
                to: CGPoint(x: center.x, y: center.y - r),
                control1: CGPoint(x: center.x + (isWaxing ? terminatorX : -terminatorX) * 1.25, y: center.y + r * 0.55),
                control2: CGPoint(x: center.x + (isWaxing ? terminatorX : -terminatorX) * 1.25, y: center.y - r * 0.55)
            )
            litPath.closeSubpath()

            context.fill(litPath, with: .color(Color(hex: "#E2E8F0")))
            context.stroke(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.25)), lineWidth: 1)
        }
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
    }
}

/// Layered custom atmospheric weather icon badge combining SF Symbols and ambient glow.
public struct WeatherIconView: View {
    public let condition: WeatherConditionCode
    public var isDaytime: Bool = true
    public var size: CGFloat = 34

    public init(condition: WeatherConditionCode, isDaytime: Bool = true, size: CGFloat = 34) {
        self.condition = condition
        self.isDaytime = isDaytime
        self.size = size
    }

    private var iconTint: Color {
        switch condition {
        case .clear, .mainlyClear: return isDaytime ? Color(hex: "#FBBF24") : Color(hex: "#CBD5E1")
        case .partlyCloudy: return isDaytime ? StormTheme.accentBlue : Color(hex: "#94A3B8")
        case .thunderstorm, .thunderstormHail: return StormTheme.accentAmber
        case .rainLight, .rainModerate, .rainHeavy, .drizzle: return StormTheme.accentCyan
        case .snowLight, .snowModerate, .snowHeavy, .snowGrains, .sleet, .freezingRain, .freezingDrizzle:
            return Color(hex: "#BAE6FD")
        default: return Color(hex: "#CBD5E1")
        }
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(iconTint.opacity(0.16))
                .frame(width: size * 1.38, height: size * 1.38)
            Image(systemName: condition.sfSymbol(isDaytime: isDaytime))
                .font(.system(size: size * 0.72, weight: .semibold))
                .symbolRenderingMode(.multicolor)
                .foregroundStyle(iconTint)
        }
        .accessibilityHidden(true)
    }
}
