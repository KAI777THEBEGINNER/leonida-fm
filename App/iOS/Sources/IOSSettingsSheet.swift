import GTAVIRadioCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct IOSSettingsSheet: View {
    @Bindable var controller: RadioPlayerController
    @Environment(\.dismiss) private var dismiss

    @State private var showFontPicker = false
    @State private var showAudioFilePicker = false
    @State private var showDownloadChecklist = false
    @State private var showCustomRemoteURL = false
    @State private var remoteURLInput: String = ""
    @State private var importConfirmationText: String?

    private var fontCatalog: HeroFontCatalog { HeroFontCatalog.shared }

    var body: some View {
        let s = controller.strings

        NavigationStack {
            Form {
                Section(s.settingsGeneralSection) {
                    Picker(s.settingsLanguageLabel, selection: $controller.language) {
                        ForEach(AppLanguage.allCases) { option in
                            Text(s.languageOptionTitle(option)).tag(option)
                        }
                    }

                    Picker(s.settingsTimeFormatLabel, selection: $controller.clockTimeFormat) {
                        ForEach(ClockTimeFormat.allCases) { option in
                            Text(s.clockTimeFormatTitle(option)).tag(option)
                        }
                    }
                }

                Section(s.settingsAppearanceSection) {
                    Picker(s.settingsHeroFontLabel, selection: $controller.heroFontStyle) {
                        ForEach(HeroFontStyle.allCases) { style in
                            Text(s.heroFontStyleTitle(style)).tag(style)
                        }
                    }

                    if controller.heroFontStyle == .pricedown {
                        if fontCatalog.isPricedownInstalled {
                            HStack(spacing: 12) {
                                Label("Pricedown", systemImage: "textformat")
                                    .foregroundStyle(.primary)
                                Spacer()
                                HStack(spacing: 4) {
                                    Image(systemName: "checkmark.circle.fill")
                                    Text(s.iosDownloadedStatus)
                                }
                                .font(.subheadline)
                                .foregroundStyle(.green)
                            }
                        } else {
                            if fontCatalog.isDownloadingPricedown {
                                HStack(spacing: 10) {
                                    ProgressView()
                                    Text(s.iosDownloadingFontStatus)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            } else {
                                Button {
                                    IOSHaptics.lightImpact()
                                    Task {
                                        await fontCatalog.downloadPricedownFont()
                                    }
                                } label: {
                                    Label(s.iosDownloadPricedownButton, systemImage: "arrow.down.circle")
                                }
                            }

                            if let errorText = fontCatalog.pricedownDownloadError {
                                Text(errorText)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Button {
                                IOSHaptics.lightImpact()
                                showFontPicker = true
                            } label: {
                                Label(s.iosImportFontButton, systemImage: "square.and.arrow.down.on.square")
                            }
                        }
                    }
                }

                Section(s.settingsAudioSection) {
                    Toggle(s.settingsTuningStatic, isOn: $controller.tuningStaticEnabled)

                    Picker(s.settingsAnalogGrain, selection: $controller.grainLevel) {
                        ForEach(AnalogGrainLevel.allCases) { level in
                            Text(s.grainLevelTitle(level)).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)

                    LabeledContent(s.audioOutputTitle) {
                        IOSAudioRoutePickerView(buttonSize: 32)
                            .frame(width: 32, height: 32)
                    }
                }

                Section(s.settingsLibrarySection) {
                    let total = controller.stations.count
                    let localReady = max(0, total - controller.missingLocalAudioCount)
                    let isFullLocal = total > 0 && localReady == total

                    LabeledContent(s.settingsAudioSourceLabel) {
                        Text(audioSourceStatus(strings: s))
                            .font(.caption)
                            .foregroundStyle(isFullLocal ? Color.green : Color.secondary)
                            .multilineTextAlignment(.trailing)
                    }

                    if let progress = controller.downloadProgress, progress.isRunning {
                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(
                                    s.iosDownloadProgressLabel(
                                        completed: progress.completedCount,
                                        total: progress.totalCount,
                                        stationName: progress.currentStationName ?? ""
                                    )
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)

                                ProgressView(value: progress.overallFraction)

                                Text(
                                    s.iosDownloadProgressBytesLabel(
                                        downloadedText: Self.formatByteCount(progress.downloadedBytes),
                                        totalText: Self.formatByteCount(progress.totalExpectedBytes),
                                        percent: progress.percentageInt
                                    )
                                )
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                            }

                            Button {
                                IOSHaptics.lightImpact()
                                controller.cancelOfflineAudioDownload()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title3)
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(s.iosDownloadCancelButton)
                        }
                    } else if let progress = controller.downloadProgress, !progress.failedStationIDs.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(
                                s.iosDownloadCompleteSummary(
                                    downloaded: progress.completedCount,
                                    failed: progress.failedStationIDs.count
                                )
                            )
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)

                            if controller.effectiveRemoteAudioBaseURL != nil && controller.missingLocalAudioCount > 0 {
                                Button {
                                    IOSHaptics.lightImpact()
                                    showDownloadChecklist = true
                                } label: {
                                    Label(
                                        s.iosDownloadOfflineButton(missingCount: controller.missingLocalAudioCount),
                                        systemImage: "arrow.down.circle"
                                    )
                                }
                            }
                        }
                    } else if isFullLocal {
                        HStack(spacing: 12) {
                            Label(s.iosRemoteDownloadRowTitle, systemImage: "arrow.down.circle")
                                .foregroundStyle(.primary)
                            Spacer()
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark.circle.fill")
                                Text(s.iosDownloadedStatus)
                            }
                            .font(.subheadline)
                            .foregroundStyle(.green)
                        }
                    } else if controller.effectiveRemoteAudioBaseURL != nil && controller.missingLocalAudioCount > 0 {
                        Button {
                            IOSHaptics.lightImpact()
                            showDownloadChecklist = true
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Image(systemName: "arrow.down.circle")
                                    .foregroundStyle(.tint)
                                    .frame(width: 22, alignment: .center)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(s.iosDownloadOfflineButton(missingCount: controller.missingLocalAudioCount))
                                        .foregroundStyle(.tint)

                                    if controller.resolvedRemoteAudioBaseURL == nil {
                                        Text(s.iosDefaultRemoteDisclaimer)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                        }
                    }

                    Button {
                        IOSHaptics.lightImpact()
                        showAudioFilePicker = true
                    } label: {
                        Label(s.iosImportAudioFilesButton, systemImage: "square.and.arrow.down.on.square")
                    }

                    if let importConfirmationText {
                        Text(importConfirmationText)
                            .font(.caption)
                            .foregroundStyle(.green)
                    }

                    DisclosureGroup(s.settingsCustomRemoteDisclosureTitle, isExpanded: $showCustomRemoteURL) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                TextField(s.settingsRemoteAudioPlaceholder, text: $remoteURLInput)
                                    .textFieldStyle(.roundedBorder)
                                    .keyboardType(.URL)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .submitLabel(.done)
                                    .onSubmit { applyRemoteURL() }

                                Button(s.settingsApplyButton) {
                                    applyRemoteURL()
                                }
                                .buttonStyle(.bordered)
                                .disabled(!isRemoteInputDirty)

                                Button(s.settingsClearButton) {
                                    remoteURLInput = ""
                                    controller.applyRemoteAudioBaseURL("")
                                }
                                .buttonStyle(.bordered)
                                .disabled(controller.remoteAudioBaseURLString.isEmpty)
                            }

                            if isRemoteInputInvalid {
                                Text(s.settingsRemoteAudioInvalidHint)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.top, 4)
                    }
                }
            }
            .navigationTitle("Leonida FM")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(s.done) { dismiss() }
                }
            }
        }
        .fileImporter(
            isPresented: $showFontPicker,
            allowedContentTypes: [.font],
            allowsMultipleSelection: false
        ) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            IOSHaptics.lightImpact()
            _ = fontCatalog.importFontFile(from: url)
        }
        .fileImporter(
            isPresented: $showAudioFilePicker,
            allowedContentTypes: [.mpeg4Audio, .audio],
            allowsMultipleSelection: true
        ) { result in
            guard case .success(let urls) = result else { return }
            let imported = controller.importLocalAudioFiles(from: urls)
            if imported > 0 {
                IOSHaptics.lightImpact()
                importConfirmationText = s.iosImportedFilesNotice(count: imported)
                Task {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    importConfirmationText = nil
                }
            }
        }
        .onAppear {
            fontCatalog.registerBundledFonts()
            fontCatalog.refreshSystemFonts()
            remoteURLInput = controller.remoteAudioBaseURLString
            showCustomRemoteURL = !controller.remoteAudioBaseURLString.isEmpty
        }
        .onChange(of: controller.remoteAudioBaseURLString) { _, newValue in
            remoteURLInput = newValue
        }
        .sheet(isPresented: $showDownloadChecklist) {
            IOSDownloadChecklistSheet(controller: controller)
        }
        .preferredColorScheme(.dark)
    }

    private var trimmedRemoteInput: String {
        remoteURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isRemoteInputDirty: Bool {
        trimmedRemoteInput != controller.remoteAudioBaseURLString
    }

    private var isRemoteInputInvalid: Bool {
        let trimmed = trimmedRemoteInput
        guard !trimmed.isEmpty else { return false }
        return RadioPlayerController.validatedRemoteAudioBaseURL(from: trimmed) == nil
    }

    private func applyRemoteURL() {
        guard !isRemoteInputInvalid else { return }
        IOSHaptics.lightImpact()
        controller.applyRemoteAudioBaseURL(remoteURLInput)
    }

    nonisolated static func formatByteCount(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(0, bytes))
    }

    private func audioSourceStatus(strings s: RadioStrings) -> String {
        let total = controller.stations.count
        let localReady = max(0, total - controller.missingLocalAudioCount)

        if total > 0 && localReady == total {
            return s.settingsSourceStatusLocal(ready: localReady, total: total)
        }
        if controller.effectiveRemoteAudioBaseURL != nil {
            return s.settingsSourceStatusLocalAndRemote(localReady: localReady, total: total)
        }
        return s.settingsSourceStatusMetadataOnly
    }
}

private struct IOSDownloadChecklistSheet: View {
    @Bindable var controller: RadioPlayerController
    @Environment(\.dismiss) private var dismiss

    @State private var selectedIDs: Set<String> = []

    private var missingStations: [Station] {
        controller.stations.filter { !controller.isLocallyDownloaded($0) }
    }

    private var selectedStations: [Station] {
        missingStations.filter { selectedIDs.contains($0.id) }
    }

    private var selectedBytes: Int64 {
        selectedStations.reduce(Int64(0)) { $0 + RadioDefaults.estimatedByteSize(for: $1) }
    }

    private var allMissingSelected: Bool {
        !missingStations.isEmpty && missingStations.allSatisfy { selectedIDs.contains($0.id) }
    }

    private var selectAllBinding: Binding<Bool> {
        Binding(
            get: { allMissingSelected },
            set: { newValue in
                IOSHaptics.lightImpact()
                selectedIDs = newValue ? Set(missingStations.map(\.id)) : []
            }
        )
    }

    var body: some View {
        let s = controller.strings

        NavigationStack {
            List {
                Section {
                    Toggle(isOn: selectAllBinding) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.iosSelectAllButton)
                            Text(
                                s.iosSelectedSummary(
                                    count: selectedStations.count,
                                    sizeText: IOSSettingsSheet.formatByteCount(selectedBytes)
                                )
                            )
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(missingStations.isEmpty)
                }

                Section {
                    ForEach(controller.stations) { station in
                        let isDownloaded = controller.isLocallyDownloaded(station)
                        let sizeText = IOSSettingsSheet.formatByteCount(RadioDefaults.estimatedByteSize(for: station))
                        let logo = IOSStationLogoView(
                            url: controller.logoURL(for: station),
                            size: 34,
                            cornerRadius: 8,
                            monogram: IOSStationMonogram.text(for: station, language: controller.resolvedLanguage)
                        )

                        if isDownloaded {
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(.secondary)
                                logo
                                    .opacity(0.5)
                                Text(s.stationName(for: station))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Spacer()
                                Text(sizeText)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Text(s.iosDownloadedStatus)
                                    .font(.caption)
                                    .foregroundStyle(.green)
                            }
                        } else {
                            let isSelected = selectedIDs.contains(station.id)
                            Button {
                                IOSHaptics.lightImpact()
                                var t = Transaction()
                                t.disablesAnimations = true
                                withTransaction(t) {
                                    if isSelected {
                                        selectedIDs.remove(station.id)
                                    } else {
                                        selectedIDs.insert(station.id)
                                    }
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 22))
                                        .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                                        .animation(nil, value: isSelected)
                                        .transaction { $0.animation = nil }
                                    logo
                                    Text(s.stationName(for: station))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(sizeText)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle(s.iosSelectStationsSheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel(s.iosCancelButton)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        IOSHaptics.lightImpact()
                        let chosen = selectedIDs
                        dismiss()
                        controller.startOfflineAudioDownload(stationIDs: chosen)
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .disabled(selectedStations.isEmpty)
                }
            }
        }
        .onAppear {
            selectedIDs = Set(missingStations.map(\.id))
        }
        .preferredColorScheme(.dark)
    }
}
