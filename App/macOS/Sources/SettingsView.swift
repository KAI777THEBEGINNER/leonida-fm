import AppKit
import GTAVIRadioCore
import SwiftUI

struct SettingsView: View {
    @Bindable var controller: RadioPlayerController
    @State private var remoteURLInput: String = ""
    @State private var showChecklistPopover = false
    @State private var didCopyFilenames = false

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

                Picker(s.settingsTimeFormatLabel, selection: $controller.clockTimeFormat) {
                    ForEach(ClockTimeFormat.allCases) { option in
                        Text(s.clockTimeFormatTitle(option)).tag(option)
                    }
                }
                .pickerStyle(.segmented)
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
                let total = controller.stations.count
                let localReady = max(0, total - controller.missingAudioIDs.count)
                let isReady = controller.resolvedRemoteAudioBaseURL != nil || (total > 0 && localReady == total)

                LabeledContent(s.settingsAudioSourceLabel) {
                    Text(audioSourceStatus(strings: s))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(isReady ? .green : .orange)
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

                HStack(spacing: 10) {
                    Spacer()

                    Button(s.openFolderButton) {
                        openOrCreateLibraryFolder()
                    }

                    Button(s.settingsChooseFolderButton) {
                        if let url = LibraryFolderPicker.chooseDirectory(
                            startingAt: controller.libraryURL,
                            strings: s
                        ) {
                            controller.loadLibrary(from: url)
                        }
                    }

                    Button(s.reloadLibrary) {
                        controller.reloadLibrary()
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

                VStack(alignment: .leading, spacing: 8) {
                    Text(s.audioNotBundledNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 10) {
                        Button(s.fileChecklistButton(ready: localReady, total: total)) {
                            showChecklistPopover.toggle()
                        }
                        .popover(isPresented: $showChecklistPopover, arrowEdge: .bottom) {
                            checklistPopover(strings: s)
                        }

                        Button(didCopyFilenames ? s.copiedConfirmation : s.copyFilenamesButton) {
                            copyFilenames()
                        }
                        .disabled(controller.stations.isEmpty)

                        Spacer()

                        Link(s.setupGuideCTA, destination: RadioLinks.audioSetupGuideURL)
                    }
                    .controlSize(.small)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 470)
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

    private func openOrCreateLibraryFolder() {
        try? FileManager.default.createDirectory(
            at: controller.libraryURL,
            withIntermediateDirectories: true
        )
        NSWorkspace.shared.open(controller.libraryURL)
    }

    private func copyFilenames() {
        let filenames = controller.stations.map(\.audioFile).joined(separator: "\n")
        guard !filenames.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(filenames, forType: .string)
        didCopyFilenames = true
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            didCopyFilenames = false
        }
    }

    @ViewBuilder
    private func checklistPopover(strings s: RadioStrings) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(s.fileChecklistButton(
                    ready: max(0, controller.stations.count - controller.missingAudioIDs.count),
                    total: controller.stations.count
                ))
                .font(.headline)

                Spacer()

                Button(didCopyFilenames ? s.copiedConfirmation : s.copyFilenamesButton) {
                    copyFilenames()
                }
                .controlSize(.small)
            }

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(controller.stations) { station in
                        let present = !controller.missingAudioIDs.contains(station.id)
                        HStack(spacing: 8) {
                            Image(systemName: present ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(present ? .green : .yellow)
                                .font(.caption)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(station.audioFile)
                                    .font(.system(.caption, design: .monospaced).weight(.medium))
                                Text("\(station.id).m4a · \(s.stationName(for: station))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(width: 360, height: 380)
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
