import AppKit
import GTAVIRadioCore
import SwiftUI

struct SettingsView: View {
    @Bindable var controller: RadioPlayerController
    @State private var remoteURLInput: String = ""

    var body: some View {
        let s = controller.strings
        let fontCatalog = HeroFontCatalog.shared

        Form {
            Section(s.settingsGeneralSection) {
                Picker(s.settingsLanguageLabel, selection: $controller.language) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(s.languageOptionTitle(option)).tag(option)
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
                        Label(s.settingsPricedownInstalled, systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(s.settingsPricedownMissing)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)

                            HStack(spacing: 12) {
                                Link(s.settingsPricedownDownloadButton, destination: HeroFontCatalog.pricedownDownloadURL)
                                Button(s.settingsPricedownRecheckButton) {
                                    fontCatalog.refreshSystemFonts()
                                }
                            }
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
            }

            Section(s.settingsLibrarySection) {
                LabeledContent(s.settingsAudioSourceLabel) {
                    Text(audioSourceStatus(strings: s))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                LabeledContent(s.settingsLibraryFolderLabel) {
                    Text(controller.libraryURL.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                HStack {
                    Spacer()
                    Button(s.settingsChooseFolderButton) {
                        if let url = LibraryFolderPicker.chooseDirectory(
                            startingAt: controller.libraryURL,
                            strings: s
                        ) {
                            controller.loadLibrary(from: url)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    LabeledContent(s.settingsRemoteAudioLabel) {
                        HStack(spacing: 8) {
                            TextField(s.settingsRemoteAudioPlaceholder, text: $remoteURLInput)
                                .textFieldStyle(.roundedBorder)
                                .frame(minWidth: 150)
                                .onSubmit { applyRemoteURL() }

                            Button(s.settingsApplyButton) {
                                applyRemoteURL()
                            }
                            .disabled(!isRemoteInputDirty)

                            Button(s.settingsClearButton) {
                                remoteURLInput = ""
                                controller.applyRemoteAudioBaseURL("")
                            }
                            .disabled(controller.remoteAudioBaseURLString.isEmpty)
                        }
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
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            fontCatalog.refreshSystemFonts()
            remoteURLInput = controller.remoteAudioBaseURLString
        }
        .onChange(of: controller.remoteAudioBaseURLString) { _, newValue in
            remoteURLInput = newValue
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            fontCatalog.refreshSystemFonts()
        }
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
}
