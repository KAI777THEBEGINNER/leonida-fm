import AppKit
import GTAVIRadioCore
import SwiftUI

struct LayoutMetrics: Equatable, Sendable {
    let size: CGSize

    var width: CGFloat { size.width }
    var height: CGFloat { size.height }
    var isVeryCompactWidth: Bool { width < 500 }
    var isCompactWidth: Bool { width < 600 }
    var isWideWidth: Bool { width >= 1120 }
    var isShortHeight: Bool { height < 560 }

    var horizontalPadding: CGFloat {
        if width < 500 { return 16 }
        if width < 720 { return 20 }
        return 28
    }

    var maxContentWidth: CGFloat { 1280 }
    var bottomScrollPadding: CGFloat { isVeryCompactWidth ? 84 : 96 }
}

private struct ScrollMetrics: Equatable, Sendable {
    let offset: CGFloat
    let topInset: CGFloat
    let containerSize: CGSize
}

struct MainRadioView: View {
    @Bindable var controller: RadioPlayerController
    @State private var scrollOffset: CGFloat = 0
    @State private var topContentInset: CGFloat = 52
    @State private var heroHeight: CGFloat = 284
    @State private var heroContentLeadIn: CGFloat = 104
    @State private var gridLeadIn: CGFloat = 48
    @State private var firstRowTileHeight: CGFloat = 164
    @State private var viewportSize = CGSize(width: 480, height: 680)
    @State private var showToolbarTracklist = false
    @State private var showToolbarVolume = false

    private var layoutMetrics: LayoutMetrics {
        LayoutMetrics(size: viewportSize)
    }

    private var isCompactLayout: Bool {
        layoutMetrics.isCompactWidth
    }

    private var firstRowTopY: CGFloat {
        topContentInset + heroHeight + 8 + gridLeadIn - scrollOffset
    }

    private var topBarBlurProgress: Double {
        let start = max(6, heroContentLeadIn - 18)
        let rampDistance: CGFloat = 92
        let clamped = min(1.0, max(0.0, Double((scrollOffset - start) / rampDistance)))
        return clamped * clamped * (3.0 - 2.0 * clamped)
    }

    var body: some View {
        let s = controller.strings
        let metrics = layoutMetrics

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                StationHeroView(
                    controller: controller,
                    layout: metrics
                ) { totalHeight, leadIn in
                    heroHeight = totalHeight
                    heroContentLeadIn = leadIn
                }

                StationListView(
                    controller: controller,
                    layout: metrics,
                    onChooseFolder: selectLibraryFolder
                ) { newGridLeadIn, newTileHeight in
                    gridLeadIn = newGridLeadIn
                    firstRowTileHeight = newTileHeight
                }
            }
            .frame(maxWidth: metrics.maxContentWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.bottom, metrics.bottomScrollPadding)
        }
        .scrollContentBackground(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .scrollEdgeEffectHidden(true, for: .top)
        .onScrollGeometryChange(for: ScrollMetrics.self) { geo in
            ScrollMetrics(
                offset: geo.contentOffset.y + geo.contentInsets.top,
                topInset: geo.contentInsets.top,
                containerSize: geo.containerSize
            )
        } action: { _, newMetrics in
            scrollOffset = newMetrics.offset
            topContentInset = newMetrics.topInset
            if newMetrics.containerSize.width > 0 && newMetrics.containerSize.height > 0 {
                viewportSize = newMetrics.containerSize
            }
        }
        .overlay(alignment: .top) {
            TopToolbarBlurOverlay(
                height: topContentInset + 84,
                progress: topBarBlurProgress
            )
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FloatingNowPlayingBarView(
                controller: controller,
                layout: metrics,
                showsAuxControls: isCompactLayout
            )
        }
        .background {
            ZStack {
                LoadscreenCarouselView(
                    urls: controller.loadscreenURLs,
                    isPlaying: controller.isPlaying,
                    blurAnchorY: firstRowTopY,
                    firstRowTileHeight: firstRowTileHeight
                )
                BackdropFilmVeilView()
            }
            .ignoresSafeArea()
        }
        .background(
            WindowChromeConfigurator(
                isTitleVisible: true,
                minimumContentSize: NSSize(width: 480, height: 460)
            )
            .allowsHitTesting(false)
        )
        .preferredColorScheme(.dark)
        .frame(minWidth: 480, minHeight: 460)
        .navigationTitle("Leonida FM")
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .toolbar {
            if isCompactLayout {
                ToolbarItem(placement: .primaryAction) {
                    sortMenuButton(strings: s)
                }

                ToolbarSpacer(.fixed, placement: .primaryAction)

                ToolbarItem(placement: .primaryAction) {
                    tabPicker(strings: s)
                }
            } else {
                ToolbarItem(placement: .principal) {
                    sortMenuButton(strings: s)
                }

                ToolbarSpacer(.fixed, placement: .principal)

                ToolbarItem(placement: .principal) {
                    tabPicker(strings: s)
                }

                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        showToolbarVolume.toggle()
                    } label: {
                        Image(systemName: RadioMuteButton.symbolName(isMuted: controller.isMuted, volume: controller.volume))
                    }
                    .help(s.volumeTooltip)
                    .popover(isPresented: $showToolbarVolume, arrowEdge: .bottom) {
                        HStack(spacing: 10) {
                            RadioMuteButton(controller: controller, iconSize: 15, frameSize: 26)
                            RadioVolumeSlider(controller: controller, width: 132)
                        }
                        .padding(12)
                    }

                    Button {
                        showToolbarTracklist.toggle()
                    } label: {
                        Image(systemName: "list.bullet")
                            .foregroundStyle(showToolbarTracklist ? Color.pink : Color.primary)
                    }
                    .disabled(controller.activeStation == nil)
                    .help(s.viewTracklist)
                    .popover(isPresented: $showToolbarTracklist, arrowEdge: .bottom) {
                        TracklistSidebarView(controller: controller)
                            .frame(width: 320, height: 420)
                    }
                }
            }
        }
        .onChange(of: isCompactLayout) { _, compact in
            if compact {
                showToolbarVolume = false
                showToolbarTracklist = false
            }
        }
        .onAppear {
            controller.searchQuery = ""
        }
        .onKeyPress(.space) {
            controller.togglePlayPause()
            return .handled
        }
    }

    @ViewBuilder
    private func sortMenuButton(strings s: RadioStrings) -> some View {
        Menu {
            Picker(s.sortButtonTooltip, selection: $controller.sortOrder) {
                ForEach(StationSortOrder.allCases) { order in
                    Text(s.sortOrderTitle(order)).tag(order)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .foregroundStyle(controller.sortOrder == .alphabetical ? Color.pink : Color.primary)
        }
        .menuIndicator(.hidden)
        .buttonBorderShape(.circle)
        .accessibilityLabel(s.sortButtonTooltip)
        .help(s.sortButtonTooltip)
    }

    @ViewBuilder
    private func tabPicker(strings s: RadioStrings) -> some View {
        Picker(s.toolbarPickerLabel, selection: $controller.selectedTab) {
            ForEach(StationTab.allCases) { tab in
                Text(s.tabTitle(tab)).tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    @MainActor
    private func selectLibraryFolder() {
        guard let url = LibraryFolderPicker.chooseDirectory(
            startingAt: controller.libraryURL,
            strings: controller.strings
        ) else {
            return
        }
        controller.loadLibrary(from: url)
    }
}

@MainActor
enum LibraryFolderPicker {
    static func chooseDirectory(startingAt currentURL: URL?, strings: RadioStrings) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = strings.folderPickerPrompt
        panel.message = strings.folderPickerMessage
        if let currentURL, FileManager.default.fileExists(atPath: currentURL.path) {
            panel.directoryURL = currentURL
        }
        guard panel.runModal() == .OK else {
            return nil
        }
        return panel.url
    }
}

private final class WindowChromeNSView: NSView {
    var desiredVisibility: NSWindow.TitleVisibility = .visible {
        didSet { applyChromeIfNeeded() }
    }
    var minimumContentSize = NSSize(width: 480, height: 460) {
        didSet { applyChromeIfNeeded() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyChromeIfNeeded()
    }

    private func applyChromeIfNeeded() {
        guard let window else { return }
        if window.titleVisibility != desiredVisibility {
            window.titleVisibility = desiredVisibility
        }
        if window.contentMinSize != minimumContentSize {
            window.contentMinSize = minimumContentSize
        }
    }
}

private struct WindowChromeConfigurator: NSViewRepresentable {
    let isTitleVisible: Bool
    let minimumContentSize: NSSize

    func makeNSView(context: Context) -> WindowChromeNSView {
        let view = WindowChromeNSView(frame: .zero)
        view.desiredVisibility = isTitleVisible ? .visible : .hidden
        view.minimumContentSize = minimumContentSize
        return view
    }

    func updateNSView(_ nsView: WindowChromeNSView, context: Context) {
        nsView.desiredVisibility = isTitleVisible ? .visible : .hidden
        nsView.minimumContentSize = minimumContentSize
    }
}
