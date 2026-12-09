import GTAVIRadioCore
import SwiftUI
import UniformTypeIdentifiers

struct IOSSettingsSheet: View {
    @Bindable var controller: RadioPlayerController
    @Environment(\.dismiss) private var dismiss

    @State private var showFolderPicker = false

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

                            Button(s.settingsPricedownRecheckButton) {
                                fontCatalog.refreshSystemFonts()
                            }
                            .font(.caption)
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
        .onAppear {
            fontCatalog.registerBundledFonts()
            fontCatalog.refreshSystemFonts()
        }
        .preferredColorScheme(.dark)
    }

    private var currentFolderPath: String {
        controller.library?.directoryURL.path ?? controller.libraryURL.path
    }

    @ViewBuilder
    private func libraryStatus(strings s: RadioStrings) -> some View {
        if let error = controller.libraryError {
            Text(error)
                .font(.caption)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        } else if controller.stations.isEmpty {
            Text(s.libraryNotLoadedTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Label(s.libraryStatusLoaded(count: controller.stations.count), systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        }
    }
}
