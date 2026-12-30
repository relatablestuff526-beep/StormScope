import SwiftUI
import UIKit
import PhotosUI
import SwiftData

/// Create or edit a persistent SwiftData SKYWARN weather observation entry with GPS fill & photo attachment.
public struct ObservationEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    public let existing: FieldObservationRecord?
    public let defaultLocation: WeatherLocation

    @State private var observedAt = Date()
    @State private var locationName = ""
    @State private var county = ""
    @State private var latitudeText = ""
    @State private var longitudeText = ""
    @State private var tempText = ""
    @State private var windText = ""
    @State private var gustText = ""
    @State private var windDirText = ""
    @State private var precipText = ""
    @State private var visibilityText = ""
    @State private var pressureText = ""
    @State private var cloudCondition = "Partly Cloudy"
    @State private var phenomenon: SkywarnPhenomenon = .rain
    @State private var notes = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var gpsStatus: String?

    private let cloudOptions = ["Clear", "Mostly Clear", "Partly Cloudy", "Mostly Cloudy", "Overcast", "Towering Cumulus", "Cumulonimbus", "Wall Cloud", "Shelf Cloud", "Fog / Stratus"]

    public init(existing: FieldObservationRecord? = nil, defaultLocation: WeatherLocation) {
        self.existing = existing
        self.defaultLocation = defaultLocation
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("When & Where") {
                    DatePicker("Observed At", selection: $observedAt)
                    TextField("Location / Cross Streets", text: $locationName)
                    TextField("County", text: $county)
                    HStack {
                        TextField("Latitude", text: $latitudeText).keyboardType(.decimalPad)
                        TextField("Longitude", text: $longitudeText).keyboardType(.numbersAndPunctuation)
                    }
                    Button {
                        Task {
                            do {
                                let loc = try await LocationService.shared.requestCurrentLocation()
                                locationName = loc.name
                                county = loc.county ?? ""
                                latitudeText = String(format: "%.5f", loc.latitude)
                                longitudeText = String(format: "%.5f", loc.longitude)
                                gpsStatus = "GPS locked"
                            } catch {
                                gpsStatus = error.localizedDescription
                            }
                        }
                    } label: {
                        Label("Use Current GPS Coordinates", systemImage: "location.fill")
                    }
                    if let gpsStatus {
                        Text(gpsStatus).font(.caption2).foregroundStyle(.secondary)
                    }
                }

                Section("Phenomenon & Sky") {
                    Picker("Weather Phenomenon", selection: $phenomenon) {
                        ForEach(SkywarnPhenomenon.allCases) { p in
                            Label(p.rawValue, systemImage: p.sfSymbol).tag(p)
                        }
                    }
                    Picker("Cloud Conditions", selection: $cloudCondition) {
                        ForEach(cloudOptions, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section("Measured / Estimated Telemetry (SI or °C / m/s / hPa)") {
                    TextField("Temperature (°C)", text: $tempText).keyboardType(.numbersAndPunctuation)
                    TextField("Wind Speed (m/s)", text: $windText).keyboardType(.decimalPad)
                    TextField("Wind Gust (m/s)", text: $gustText).keyboardType(.decimalPad)
                    TextField("Wind Direction (° 0-360)", text: $windDirText).keyboardType(.numberPad)
                    TextField("Precipitation (mm)", text: $precipText).keyboardType(.decimalPad)
                    TextField("Visibility (km)", text: $visibilityText).keyboardType(.decimalPad)
                    TextField("Pressure (hPa)", text: $pressureText).keyboardType(.decimalPad)
                }

                Section("Notes & Photo Evidence") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 88)
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label(photoData == nil ? "Attach Weather Photo" : "Replace Attached Photo", systemImage: "photo.badge.plus")
                    }
                    .onChange(of: selectedPhotoItem) { _, item in
                        Task {
                            if let data = try? await item?.loadTransferable(type: Data.self) {
                                photoData = data
                            }
                        }
                    }
                    if let photoData, let img = UIImage(data: photoData) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        Button("Remove Photo", role: .destructive) {
                            self.photoData = nil
                        }
                    }
                }

                Section {
                    DisclaimerBanner(text: StormConstants.skywarnSafetyDisclaimer)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            .navigationTitle(existing == nil ? "New Observation" : "Edit Observation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(locationName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: populateInitialValues)
        }
    }

    private func populateInitialValues() {
        if let e = existing {
            observedAt = e.observedAt
            locationName = e.locationName
            county = e.county ?? ""
            latitudeText = e.latitude.map { String(format: "%.5f", $0) } ?? ""
            longitudeText = e.longitude.map { String(format: "%.5f", $0) } ?? ""
            tempText = e.temperatureC.map { String(format: "%.1f", $0) } ?? ""
            windText = e.windSpeedMs.map { String(format: "%.1f", $0) } ?? ""
            gustText = e.windGustMs.map { String(format: "%.1f", $0) } ?? ""
            windDirText = e.windDirectionDeg.map { String(format: "%.0f", $0) } ?? ""
            precipText = e.precipitationMm.map { String(format: "%.2f", $0) } ?? ""
            visibilityText = e.visibilityKm.map { String(format: "%.1f", $0) } ?? ""
            pressureText = e.pressureHPa.map { String(format: "%.1f", $0) } ?? ""
            cloudCondition = e.cloudCondition
            phenomenon = e.phenomenon
            notes = e.notes
            photoData = e.photoData
        } else {
            locationName = defaultLocation.name
            county = defaultLocation.county ?? ""
            latitudeText = String(format: "%.5f", defaultLocation.latitude)
            longitudeText = String(format: "%.5f", defaultLocation.longitude)
        }
    }

    private func save() {
        if let e = existing {
            e.observedAt = observedAt
            e.locationName = locationName
            e.county = county.isEmpty ? nil : county
            e.latitude = Double(latitudeText)
            e.longitude = Double(longitudeText)
            e.temperatureC = Double(tempText)
            e.windSpeedMs = Double(windText)
            e.windGustMs = Double(gustText)
            e.windDirectionDeg = Double(windDirText)
            e.precipitationMm = Double(precipText)
            e.visibilityKm = Double(visibilityText)
            e.pressureHPa = Double(pressureText)
            e.cloudCondition = cloudCondition
            e.phenomenonRaw = phenomenon.rawValue
            e.notes = notes
            e.photoData = photoData
            e.updatedAt = Date()
        } else {
            let record = FieldObservationRecord(
                observedAt: observedAt,
                locationName: locationName,
                county: county.isEmpty ? nil : county,
                latitude: Double(latitudeText),
                longitude: Double(longitudeText),
                temperatureC: Double(tempText),
                windSpeedMs: Double(windText),
                windGustMs: Double(gustText),
                windDirectionDeg: Double(windDirText),
                precipitationMm: Double(precipText),
                visibilityKm: Double(visibilityText),
                pressureHPa: Double(pressureText),
                cloudCondition: cloudCondition,
                phenomenonRaw: phenomenon.rawValue,
                notes: notes,
                photoData: photoData
            )
            modelContext.insert(record)
        }
        try? modelContext.save()
        StormHaptics.notification(.success)
        dismiss()
    }
}
