import SwiftUI
import CoreLocation

/// Hub Two: Interactive Public Radar Workstation.
public struct RadarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var appState: AppState
    @State private var viewModel = RadarViewModel()
    @State private var showLayersSheet = false

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Product Picker Strip
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(RadarProduct.allCases) { product in
                            let selected = viewModel.selectedProduct == product
                            Button {
                                StormHaptics.selection()
                                Task { await viewModel.switchProduct(product, location: appState.selectedLocation) }
                            } label: {
                                Text(product.shortName)
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .foregroundStyle(selected ? .white : StormTheme.primaryText(for: colorScheme))
                                    .background(
                                        selected ? StormTheme.accentBlue : StormTheme.cardFill(for: colorScheme),
                                        in: Capsule()
                                    )
                                    .overlay(Capsule().strokeBorder(StormTheme.cardBorder(for: colorScheme), lineWidth: 0.7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let err = viewModel.error {
                    StormErrorBanner(error: err) {
                        Task { await viewModel.load(location: appState.selectedLocation) }
                    }
                }

                // Radar Map Viewport
                ZStack(alignment: .topTrailing) {
                    RadarMapView(
                        centerCoordinate: appState.selectedLocation.coordinate,
                        spanDelta: viewModel.focusSpan,
                        recenterToken: viewModel.recenterToken,
                        activeFrame: viewModel.activeFrame,
                        overlayOpacity: viewModel.overlayOpacity,
                        warnings: viewModel.warnings,
                        countyPolygons: viewModel.countyPolygons,
                        showWarnings: viewModel.showWarnings,
                        showCounties: viewModel.showCounties,
                        showKDTXRings: viewModel.showKDTXRings,
                        steeringVector: viewModel.showSteeringVector ? viewModel.steeringVector : nil
                    )
                    .frame(height: 410)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(StormTheme.cardBorder(for: colorScheme), lineWidth: 1)
                    )

                    // Floating Timestamp & Controls
                    VStack(alignment: .trailing, spacing: 8) {
                        if let active = viewModel.activeFrame {
                            HStack(spacing: 5) {
                                Circle().fill(StormTheme.accentEmerald).frame(width: 6, height: 6)
                                Text(StormDateFormatters.utcZuluTime(from: active.timestamp))
                                    .font(.caption2.weight(.bold).monospacedDigit())
                                Text("·")
                                Text(StormDateFormatters.shortTime(from: active.timestamp))
                                    .font(.caption2.monospacedDigit())
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.black.opacity(0.68), in: Capsule())
                        }

                        mapFloatButton(icon: "location.fill", label: "Center") {
                            viewModel.recenter(span: 2.2)
                        }
                        mapFloatButton(icon: "square.3.layers.3d", label: "Layers") {
                            showLayersSheet = true
                        }
                        mapFloatButton(icon: "arrow.clockwise", label: "Refresh") {
                            Task { await viewModel.load(location: appState.selectedLocation) }
                        }
                    }
                    .padding(10)
                }

                // Playback Timeline Controls
                GlassCard(padding: 12) {
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            Button {
                                StormHaptics.selection()
                                viewModel.stepFrame(delta: -1)
                            } label: {
                                Image(systemName: "backward.frame.fill")
                                    .font(.title3)
                            }
                            .disabled(viewModel.frames.count <= 1)

                            Button {
                                StormHaptics.impact(.light)
                                viewModel.togglePlayback()
                            } label: {
                                Image(systemName: viewModel.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                    .font(.system(size: 36))
                                    .foregroundStyle(StormTheme.accentBlue)
                            }
                            .disabled(viewModel.frames.count <= 1)

                            Button {
                                StormHaptics.selection()
                                viewModel.stepFrame(delta: 1)
                            } label: {
                                Image(systemName: "forward.frame.fill")
                                    .font(.title3)
                            }
                            .disabled(viewModel.frames.count <= 1)

                            if viewModel.frames.count > 1 {
                                Slider(
                                    value: Binding(
                                        get: { Double(viewModel.frameIndex) },
                                        set: {
                                            viewModel.stopPlayback()
                                            viewModel.frameIndex = Int($0.rounded())
                                        }
                                    ),
                                    in: 0...Double(max(1, viewModel.frames.count - 1)),
                                    step: 1
                                )
                                .tint(StormTheme.accentBlue)
                            } else {
                                Text("Latest snapshot only")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            Menu {
                                Button("0.5× Slow") { viewModel.playbackSpeed = 0.5 }
                                Button("1.0× Normal") { viewModel.playbackSpeed = 1.0 }
                                Button("2.0× Fast") { viewModel.playbackSpeed = 2.0 }
                            } label: {
                                Text(String(format: "%.1f×", viewModel.playbackSpeed))
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(StormTheme.subtleFill(for: colorScheme), in: Capsule())
                            }
                        }

                        // Legend Bar
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(viewModel.selectedProduct.legendTitle)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("Opacity \(Int(viewModel.overlayOpacity * 100))%")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            HStack(spacing: 2) {
                                ForEach(viewModel.selectedProduct.legendStops, id: \.label) { stop in
                                    VStack(spacing: 2) {
                                        RoundedRectangle(cornerRadius: 2)
                                            .fill(Color(hex: stop.hex))
                                            .frame(height: 8)
                                        Text(stop.label)
                                            .font(.system(size: 8).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                        }
                    }
                }

                // Storm Steering Motion Vector Card
                if let vector = viewModel.steeringVector {
                    GlassCard(padding: 12) {
                        HStack {
                            Image(systemName: "arrow.up.right.circle.fill")
                                .font(.title2)
                                .foregroundStyle(StormTheme.accentAmber)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text("Estimated Storm Motion")
                                        .font(.caption.weight(.bold))
                                    DataOriginBadge(origin: .estimated)
                                }
                                Text("Toward \(StormUnitConverter.cardinalDirection(fromDegrees: vector.headingDegrees)) (\(Int(vector.headingDegrees))°) at \(StormUnitConverter.formatWind(vector.speedMs, prefs: appState.unitPreferences))")
                                    .font(.caption2.monospacedDigit())
                                Text(vector.sourceDescription)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }
                }

                // Product Attribution & Honest Limitations
                GlassCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("SOURCE & ATTRIBUTION")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            DataOriginBadge(origin: viewModel.error == nil ? .live : .unavailable)
                        }
                        Text(viewModel.selectedProduct.sourceAttribution)
                            .font(.caption.weight(.semibold))
                        if let note = viewModel.selectedProduct.limitationNote {
                            Text("Note: \(note)")
                                .font(.caption2)
                                .foregroundStyle(StormTheme.accentAmber)
                        }
                        Text("Base Velocity (SRM) & Dual-Pol Correlation Coefficient (CC) Level-II products are not publicly served as lightweight XYZ tiles without a dedicated decoding pipeline; StormScope avoids fabricating velocity fields.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .task(id: appState.selectedLocation.id) {
            await viewModel.load(location: appState.selectedLocation)
        }
        .onDisappear {
            viewModel.stopPlayback()
        }
        .sheet(isPresented: $showLayersSheet) {
            radarLayersSheet
        }
    }

    private func mapFloatButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(.black.opacity(0.62), in: Circle())
        }
        .accessibilityLabel(label)
    }

    private var radarLayersSheet: some View {
        NavigationStack {
            Form {
                Section("Overlays") {
                    Toggle("NWS Warning Polygons (\(viewModel.warnings.count))", isOn: $viewModel.showWarnings)
                    Toggle("SE MI County Boundaries", isOn: $viewModel.showCounties)
                    Toggle("KDTX Station & Range Rings (50/100/150 mi)", isOn: $viewModel.showKDTXRings)
                    Toggle("Est. Storm Steering Vector (1-hr arrow)", isOn: $viewModel.showSteeringVector)
                }
                Section("Radar Layer Opacity") {
                    Slider(value: $viewModel.overlayOpacity, in: 0.25...1.0)
                    Text("\(Int(viewModel.overlayOpacity * 100))% opacity")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Radar Layers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showLayersSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
