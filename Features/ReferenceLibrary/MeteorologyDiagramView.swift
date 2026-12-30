import SwiftUI

/// Native SwiftUI Canvas / vector educational diagrams rendered offline inside Reference Library articles.
public struct MeteorologyDiagramView: View {
    public let type: ReferenceDiagramType

    public init(type: ReferenceDiagramType) {
        self.type = type
    }

    public var body: some View {
        switch type {
        case .atmosphericLayers:
            atmosphericLayersDiagram
        case .weatherFronts:
            weatherFrontsDiagram
        case .supercellStructure:
            supercellDiagram
        case .cloudAltitudes:
            cloudAltitudesDiagram
        case .radarBeamCurvature:
            radarBeamDiagram
        case .tropicalCyclone:
            tropicalCycloneDiagram
        case .none:
            EmptyView()
        }
    }

    private var atmosphericLayersDiagram: some View {
        VStack(spacing: 3) {
            layerBar("Thermosphere (>85 km)", "Aurora · Extreme Solar Warming", Color(hex: "#312E81"))
            layerBar("Mesosphere (50–85 km)", "Coldest Layer (~-90°C) · Meteors", Color(hex: "#1E3A8A"))
            layerBar("Stratosphere (12–50 km)", "Ozone Layer · Temp Rises w/ Height", Color(hex: "#0369A1"))
            layerBar("Troposphere (0–12 km)", "All Weather · Storms · Lapse ~6.5°C/km", Color(hex: "#0284C7"))
        }
        .padding(8)
        .background(Color.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
    }

    private func layerBar(_ title: String, _ detail: String, _ color: Color) -> some View {
        HStack {
            Text(title).font(.caption2.weight(.bold)).foregroundStyle(.white)
            Spacer()
            Text(detail).font(.system(size: 9)).foregroundStyle(.white.opacity(0.85))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(color, in: RoundedRectangle(cornerRadius: 8))
    }

    private var weatherFrontsDiagram: some View {
        VStack(spacing: 8) {
            frontSymbolRow("Cold Front", color: StormTheme.accentBlue, desc: "Dense cold air wedges sharply under warm air")
            frontSymbolRow("Warm Front", color: StormTheme.accentCrimson, desc: "Warm air glides smoothly above cool air")
            frontSymbolRow("Occluded Front", color: StormTheme.accentViolet, desc: "Fast cold front overtakes warm front aloft")
            frontSymbolRow("Stationary Front", color: StormTheme.accentAmber, desc: "Balanced opposing air masses stall in place")
        }
        .padding(12)
        .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 12))
    }

    private func frontSymbolRow(_ name: String, color: Color, desc: String) -> some View {
        HStack(spacing: 10) {
            Rectangle().fill(color).frame(width: 44, height: 4)
            VStack(alignment: .leading) {
                Text(name).font(.caption2.weight(.bold)).foregroundStyle(color)
                Text(desc).font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var supercellDiagram: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            // Ground
            ctx.fill(Path(CGRect(x: 0, y: h - 18, width: w, height: 18)), with: .color(Color(hex: "#14532D")))
            // Anvil
            let anvil = Path { p in
                p.move(to: CGPoint(x: w * 0.25, y: h * 0.22))
                p.addLine(to: CGPoint(x: w * 0.92, y: h * 0.14))
                p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.36))
                p.addLine(to: CGPoint(x: w * 0.56, y: h * 0.38))
                p.addLine(to: CGPoint(x: w * 0.42, y: h * 0.72))
                p.addLine(to: CGPoint(x: w * 0.22, y: h * 0.72))
                p.closeSubpath()
            }
            ctx.fill(anvil, with: .color(Color.white.opacity(0.18)))
            ctx.stroke(anvil, with: .color(Color.cyan.opacity(0.75)), lineWidth: 1.5)

            // Wall cloud
            let wall = Path(CGRect(x: w * 0.24, y: h * 0.70, width: w * 0.14, height: 14))
            ctx.fill(wall, with: .color(Color(hex: "#475569")))

            // Rain shaft (FFD)
            for i in 0..<6 {
                let x = w * 0.56 + CGFloat(i) * 14
                var line = Path()
                line.move(to: CGPoint(x: x, y: h * 0.38))
                line.addLine(to: CGPoint(x: x - 6, y: h - 18))
                ctx.stroke(line, with: .color(Color.cyan.opacity(0.65)), lineWidth: 2)
            }
            // Rotating updraft arrow
            var updraft = Path()
            updraft.move(to: CGPoint(x: w * 0.30, y: h * 0.72))
            updraft.addCurve(to: CGPoint(x: w * 0.45, y: h * 0.26), control1: CGPoint(x: w * 0.26, y: h * 0.48), control2: CGPoint(x: w * 0.48, y: h * 0.46))
            ctx.stroke(updraft, with: .color(StormTheme.accentOrange), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        .frame(height: 150)
        .overlay(alignment: .bottomLeading) {
            Text("Wall Cloud / Rotating Updraft").font(.system(size: 9, weight: .bold)).foregroundStyle(StormTheme.accentOrange).padding(8)
        }
        .overlay(alignment: .bottomTrailing) {
            Text("Forward-Flank Rain").font(.system(size: 9, weight: .bold)).foregroundStyle(StormTheme.accentCyan).padding(8)
        }
        .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 12))
    }

    private var cloudAltitudesDiagram: some View {
        VStack(alignment: .leading, spacing: 6) {
            altRow("High (>6 km)", "Cirrus · Cirrostratus · Cirrocumulus (Ice)", 0.2)
            altRow("Mid (2–6 km)", "Altostratus · Altocumulus", 0.55)
            altRow("Low (0–2 km)", "Stratus · Stratocumulus · Cumulus", 0.85)
            altRow("Vertical", "Cumulonimbus (Surface to Tropopause)", 1.0)
        }
        .padding(10)
        .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 12))
    }

    private func altRow(_ tier: String, _ desc: String, _ opacity: Double) -> some View {
        HStack {
            Text(tier).font(.caption2.weight(.bold)).frame(width: 78, alignment: .leading).foregroundStyle(StormTheme.accentCyan)
            Text(desc).font(.system(size: 10)).foregroundStyle(.primary)
            Spacer()
        }
        .padding(7)
        .background(StormTheme.accentBlue.opacity(0.14 * opacity + 0.06), in: RoundedRectangle(cornerRadius: 8))
    }

    private var radarBeamDiagram: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            // Curved Earth arc
            var earth = Path()
            earth.move(to: CGPoint(x: 0, y: h - 14))
            earth.addQuadCurve(to: CGPoint(x: w, y: h + 8), control: CGPoint(x: w * 0.45, y: h - 32))
            ctx.stroke(earth, with: .color(StormTheme.accentEmerald), lineWidth: 3)

            // Radar beam rising straight (0.5 deg) while Earth curves downward
            var beam = Path()
            beam.move(to: CGPoint(x: 24, y: h - 22))
            beam.addLine(to: CGPoint(x: w - 16, y: 22))
            ctx.stroke(beam, with: .color(StormTheme.accentCyan), style: StrokeStyle(lineWidth: 2.5, dash: [6, 4]))

            // Tower dot
            ctx.fill(Path(ellipseIn: CGRect(x: 18, y: h - 30, width: 12, height: 12)), with: .color(StormTheme.accentOrange))
        }
        .frame(height: 120)
        .overlay(alignment: .topTrailing) {
            Text("0.5° Beam climbs thousands of ft aloft at >100 mi").font(.system(size: 9, weight: .bold)).foregroundStyle(StormTheme.accentCyan).padding(8)
        }
        .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 12))
    }

    private var tropicalCycloneDiagram: some View {
        HStack(spacing: 6) {
            eyewallBand("Rainbands")
            eyewallBand("Eyewall (Max Wind)")
            VStack {
                Text("EYE")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(StormTheme.accentCyan)
                Text("Calm / Sinking")
                    .font(.system(size: 8))
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .background(StormTheme.accentCyan.opacity(0.12), in: Circle())
            eyewallBand("Eyewall")
            eyewallBand("Outflow")
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 12))
    }

    private func eyewallBand(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 8, weight: .bold))
            .multilineTextAlignment(.center)
            .padding(.vertical, 14)
            .padding(.horizontal, 4)
            .background(StormTheme.accentBlue.opacity(0.24), in: RoundedRectangle(cornerRadius: 6))
    }
}
