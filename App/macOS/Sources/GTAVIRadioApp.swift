import AppKit
import GTAVIRadioCore
import SwiftUI

@main
struct GTAVIRadioApp: App {
    @State private var controller = RadioPlayerController()
    @State private var showLaunchSplash = true

    init() {
        HeroFontCatalog.shared.registerBundledFonts()
        HeroFontCatalog.shared.refreshSystemFonts()
        HeroFontCatalog.shared.ensurePricedownAvailableIfNeeded()
    }

    var body: some Scene {
        let s = controller.strings

        WindowGroup("Leonida FM") {
            MainRadioView(controller: controller)
                .overlay {
                    if showLaunchSplash {
                        LaunchSplashView {
                            showLaunchSplash = false
                        }
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    HeroFontCatalog.shared.refreshSystemFonts()
                }
        }
        .defaultSize(width: 920, height: 680)
        .windowToolbarStyle(.unified)
        .commands {
            CommandMenu(s.radioMenuTitle) {
                Button(controller.isPlaying ? s.pauseShort : s.playShort) {
                    controller.togglePlayPause()
                }
                .keyboardShortcut("p", modifiers: .command)
                .disabled(controller.stations.isEmpty)

                Button(s.previousStation) {
                    controller.tunePrevious()
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(controller.stations.isEmpty)

                Button(s.nextStation) {
                    controller.tuneNext()
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(controller.stations.isEmpty)

                Divider()

                Button(activeStarMenuTitle(strings: s)) {
                    if let station = controller.activeStation {
                        controller.toggleStar(for: station)
                    }
                }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(controller.activeStation == nil)

                Divider()

                Button(s.tabTitle(.all)) { controller.selectedTab = .all }
                    .keyboardShortcut("1", modifiers: .command)
                Button(s.tabTitle(.starred)) { controller.selectedTab = .starred }
                    .keyboardShortcut("2", modifiers: .command)
            }
        }

        Settings {
            SettingsView(controller: controller)
        }
    }

    private func activeStarMenuTitle(strings s: RadioStrings) -> String {
        guard let station = controller.activeStation else {
            return s.addToLiked
        }
        return controller.isStarred(station) ? s.removeFromLiked : s.addToLiked
    }
}
