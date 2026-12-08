import AppKit
import GTAVIRadioCore
import SwiftUI

struct SettingsView: View {
    @Bindable var controller: RadioPlayerController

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
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            fontCatalog.refreshSystemFonts()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            fontCatalog.refreshSystemFonts()
        }
    }
}
