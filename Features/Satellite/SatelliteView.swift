import SwiftUI
import ImageIO
import UIKit

/// Hub Five: NOAA GOES-19 Satellite & Imagery Workstation.
public struct SatelliteView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var viewModel = SatelliteViewModel()
    @State private var showFullscreen = false

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Sector Picker
                Picker("Sector", selection: $viewModel.selectedSector) {
                    ForEach(SatelliteSector.allCases) { sec in
                        Text(sec.displayName).tag(sec)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: viewModel.selectedSector) { _, _ in
                    Task { await viewModel.load() }
                }

                // Band Picker
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SatelliteBand.allCases) { band in
                            let selected = viewModel.selectedBand == band
                            Button {
                                StormHaptics.selection()
                                viewModel.selectedBand = band
                                Task { await viewModel.load() }
                            } label: {
                                Text(band.shortName)
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .foregroundStyle(selected ? .white : StormTheme.primaryText(for: colorScheme))
                                    .background(selected ? StormTheme.accentBlue : StormTheme.cardFill(for: colorScheme), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let err = viewModel.error {
                    StormErrorBanner(error: err) {
                        Task { await viewModel.load() }
                    }
                }

                if let asset = viewModel.asset {
                    FreshnessBar(metadata: asset.freshness)
                }

                // Imagery Viewport
                GlassCard(padding: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.black)
                            .frame(minHeight: 300)

                        if viewModel.isLoading && viewModel.asset == nil {
                            StormLoadingView("Downloading NOAA GOES-19 imagery…")
                        } else if let data = viewModel.asset?.imageData {
                            SatelliteImageCanvas(data: data, isAnimated: viewModel.asset?.animated ?? false)
                                .frame(minHeight: 300, maxHeight: 420)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .onTapGesture {
                                    showFullscreen = true
                                }
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "photo.badge.exclamationmark")
                                    .font(.title)
                                    .foregroundStyle(.secondary)
                                Text("Satellite frame unavailable")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if viewModel.isLoading && viewModel.asset != nil {
                            ProgressView()
                                .padding(10)
                                .background(.black.opacity(0.6), in: Circle())
                        }
                    }
                }

                // Controls Bar
                GlassCard(padding: 12) {
                    HStack(spacing: 10) {
                        Toggle(isOn: $viewModel.animateLoop) {
                            Label("Loop", systemImage: "film")
                                .font(.caption.weight(.bold))
                        }
                        .toggleStyle(.button)
                        .tint(StormTheme.accentCyan)
                        .disabled(!viewModel.supportsAnimation)
                        .onChange(of: viewModel.animateLoop) { _, _ in
                            Task { await viewModel.load() }
                        }

                        Button {
                            Task { await viewModel.load() }
                        } label: {
                            Label("Refresh", systemImage: "arrow.clockwise")
                                .font(.caption.weight(.bold))
                        }
                        .buttonStyle(.bordered)

                        Spacer()

                        Button {
                            showFullscreen = true
                        } label: {
                            Label("Fullscreen", systemImage: "arrow.up.left.and.arrow.down.right")
                                .font(.caption.weight(.bold))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(StormTheme.accentBlue)
                        .disabled(viewModel.asset?.imageData == nil)
                    }
                    if !viewModel.supportsAnimation {
                        Text("Animated GIF loops are published by NOAA for regional sectors on GeoColor, Clean IR (13), and Upper WV (08).")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                }

                // Product Educational Explanation
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionHeaderRow(title: viewModel.selectedBand.displayName, icon: "info.circle.fill", trailingText: "GOES-19 ABI")
                        Text(viewModel.selectedBand.explanation)
                            .font(.subheadline)
                        Text("Best used for: \(viewModel.selectedBand.bestFor)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(StormTheme.accentCyan)
                        if let lm = viewModel.asset?.lastModified {
                            Text("Imagery Timestamp: \(StormDateFormatters.utcTimestamp(from: lm))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Text("Attribution: NOAA / NESDIS Center for Satellite Applications and Research (STAR) — GOES-East (GOES-19).")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .task {
            if viewModel.asset == nil {
                await viewModel.load()
            }
        }
        .fullScreenCover(isPresented: $showFullscreen) {
            if let asset = viewModel.asset, let data = asset.imageData {
                SatelliteFullscreenView(asset: asset, data: data)
            }
        }
    }
}

/// Native ImageIO animated GIF & JPEG renderer (zero WebKit overhead).
public struct SatelliteImageCanvas: UIViewRepresentable {
    public let data: Data
    public let isAnimated: Bool

    public func makeUIView(context: Context) -> UIImageView {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFit
        iv.clipsToBounds = true
        iv.backgroundColor = .black
        return iv
    }

    public func updateUIView(_ uiView: UIImageView, context: Context) {
        if isAnimated, let animated = decodeAnimatedGIF(data: data) {
            uiView.image = animated
        } else {
            uiView.image = UIImage(data: data)
        }
    }

    private func decodeAnimatedGIF(data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count > 1 else { return UIImage(data: data) }
        var images: [UIImage] = []
        var totalDuration: TimeInterval = 0
        for i in 0..<min(count, 40) {
            if let cg = CGImageSourceCreateImageAtIndex(source, i, nil) {
                images.append(UIImage(cgImage: cg))
                var delay = 0.14
                if let props = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [String: Any],
                   let gif = props[kCGImagePropertyGIFDictionary as String] as? [String: Any],
                   let unclamped = (gif[kCGImagePropertyGIFUnclampedDelayTime as String] as? Double)
                    ?? (gif[kCGImagePropertyGIFDelayTime as String] as? Double),
                   unclamped > 0.02 {
                    delay = unclamped
                }
                totalDuration += delay
            }
        }
        return UIImage.animatedImage(with: images, duration: max(totalDuration, 1.0))
    }
}

public struct SatelliteFullscreenView: View {
    @Environment(\.dismiss) private var dismiss
    public let asset: SatelliteAsset
    public let data: Data
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            SatelliteImageCanvas(data: data, isAnimated: asset.animated)
                .scaleEffect(scale)
                .gesture(
                    MagnificationGesture()
                        .onChanged { value in
                            scale = max(1.0, min(4.5, lastScale * value))
                        }
                        .onEnded { _ in
                            lastScale = scale
                        }
                )
                .onTapGesture(count: 2) {
                    withAnimation { scale = scale > 1.2 ? 1.0 : 2.2; lastScale = scale }
                }

            VStack(alignment: .trailing, spacing: 8) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title)
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding()
                Spacer()
                Text("\(asset.sector.displayName) · \(asset.band.displayName)\(asset.lastModified.map { " · \(StormDateFormatters.utcTimestamp(from: $0))" } ?? "")")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(10)
                    .background(.black.opacity(0.65), in: Capsule())
                    .padding()
            }
        }
    }
}
