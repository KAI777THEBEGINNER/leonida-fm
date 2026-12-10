import GTAVIRadioCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct IOSSettingsSheet: View {
    @Bindable var controller: RadioPlayerController
    @Environment(\.dismiss) private var dismiss

    @State private var showFolderPicker = false
    @State private var showFontPicker = false
    @State private var remoteURLInput: String = ""
    @State private var didCopyFilenames = false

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
                            Label(s.iosPricedownDetected, systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                        } else {
                            Text(s.iosPricedownUnavailableNote)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)

                            HStack(spacing: 12) {
                                Button(s.iosImportFontButton) {
                                    IOSHaptics.lightImpact()
                                    showFontPicker = true
                                }
                                .font(.caption)

                                Button(s.settingsPricedownRecheckButton) {
                                    fontCatalog.refreshSystemFonts()
                                }
                                .font(.caption)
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
                    LabeledContent(s.settingsAudioSourceLabel) {
                        Text(audioSourceStatus(strings: s))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                    }

                    LabeledContent(s.settingsLibraryFolderLabel) {
                        Text(currentFolderPath)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .multilineTextAlignment(.trailing)
                    }

                    libraryStatus(strings: s)

                    Button {
                        IOSHaptics.lightImpact()
                        controller.reloadLibrary()
                    } label: {
                        Label(s.reloadLibrary, systemImage: "arrow.clockwise")
                    }

                    Button {
                        IOSHaptics.lightImpact()
                        showFolderPicker = true
                    } label: {
                        Label(s.chooseLibraryFolderCTA, systemImage: "folder")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(s.settingsRemoteAudioLabel)
                            .font(.subheadline)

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
                        } else {
                            Text(s.settingsRemoteAudioHint)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Text(s.audioNotBundledNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 14) {
                        Button(didCopyFilenames ? s.copiedConfirmation : s.copyFilenamesButton) {
                            copyFilenames()
                        }
                        .font(.caption)
                        .disabled(controller.stations.isEmpty)

                        Spacer()

                        Link(s.setupGuideCTA, destination: RadioLinks.audioSetupGuideURL)
                            .font(.caption)
                    }

                    Text(s.iosFilesHint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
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
            isPresented: $showFolderPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            IOSHaptics.lightImpact()
            controller.selectLibraryFolder(url)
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
        .onAppear {
            fontCatalog.registerBundledFonts()
            fontCatalog.refreshSystemFonts()
            remoteURLInput = controller.remoteAudioBaseURLString
        }
        .onChange(of: controller.remoteAudioBaseURLString) { _, newValue in
            remoteURLInput = newValue
        }
        .preferredColorScheme(.dark)
    }

    private var currentFolderPath: String {
        controller.library?.directoryURL.path ?? controller.libraryURL.path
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

    private func audioSourceStatus(strings s: RadioStrings) -> String {
        let total = controller.stations.count
        let localReady = max(0, total - controller.missingAudioIDs.count)

        if controller.resolvedRemoteAudioBaseURL != nil {
            return s.settingsSourceStatusRemote
        }
        if total > 0 && localReady > 0 {
            return s.settingsSourceStatusLocal(ready: localReady, total: total)
        }
        return s.settingsSourceStatusMetadataOnly
    }

    private func copyFilenames() {
        let filenames = controller.stations.map(\.audioFile).joined(separator: "\n")
        guard !filenames.isEmpty else { return }
        IOSHaptics.lightImpact()
        UIPasteboard.general.string = filenames
        didCopyFilenames = true
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            didCopyFilenames = false
        }
    }

    @ViewBuilder
    private func libraryStatus(strings s: RadioStrings) -> some View {
        let total = controller.stations.count
        let localReady = max(0, total - controller.missingAudioIDs.count)

        if let error = controller.libraryError {
            Text(error)
                .font(.caption)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        } else if total == 0 {
            Text(s.libraryNotLoadedTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if controller.resolvedRemoteAudioBaseURL != nil {
            Label(s.libraryStatusRemoteStreaming(count: total), systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        } else if localReady == total {
            Label(s.libraryStatusLoaded(count: total), systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        } else if localReady > 0 {
            Label(s.libraryStatusLocalPartial(ready: localReady, total: total), systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        } else {
            Label(s.libraryStatusMetadataOnly, systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }
}
