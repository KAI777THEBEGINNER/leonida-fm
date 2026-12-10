import GTAVIRadioCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Light haptic used for tuning / play / star interactions on iPhone.
@MainActor
enum IOSHaptics {
    static func lightImpact() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.85)
    }
}

private struct IOSScrollMetrics: Equatable, Sendable {
    let offset: CGFloat
    let topInset: CGFloat
    let containerSize: CGSize
}

private enum IOSSheetRoute: String, Identifiable {
    case settings
    case tracklist

    var id: String { rawValue }
}

struct IOSMainRadioView: View {
    @Bindable var controller: RadioPlayerController

    @State private var activeSheet: IOSSheetRoute?
    @State private var showFolderPicker = false

    @State private var scrollOffset: CGFloat = 0
    @State private var topContentInset: CGFloat = 0
    @State private var viewportWidth: CGFloat = 393
    @State private var heroHeight: CGFloat = 320
    @State private var gridLeadIn: CGFloat = 0
    @State private var firstRowTileHeight: CGFloat = 160

    private var maxColumnWidth: CGFloat { 820 }

    private var horizontalPadding: CGFloat {
        if viewportWidth < 400 { return 20 }
        if viewportWidth < 700 { return 24 }
        return 32
    }

    private var contentWidth: CGFloat {
        let column = min(viewportWidth, maxColumnWidth)
        return max(260, column - horizontalPadding * 2)
    }

    private var isEmptyLocalAudio: Bool {
        !controller.stations.isEmpty
            && controller.missingLocalAudioCount == controller.stations.count
            && controller.resolvedRemoteAudioBaseURL == nil
    }

    /// Screen-space Y of the first station row: quantized in 6pt steps and clamped once
    /// scrolled offscreen so the backdrop does not re-rasterize full-screen blur blurs at 120fps.
    private var firstRowTopY: CGFloat {
        let raw = topContentInset + heroHeight + gridLeadIn - scrollOffset
        let quantized = (raw / 6.0).rounded() * 6.0
        return max(-400, quantized)
    }

    var body: some View {
        let s = controller.strings

        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    if !isEmptyLocalAudio {
                        IOSStationHeroView(
                            controller: controller,
                            contentWidth: contentWidth,
                            horizontalPadding: horizontalPadding
                        ) { newHeight in
                            heroHeight = newHeight
                        } onOpenTracklist: {
                            activeSheet = .tracklist
                        }
                    }

                    IOSStationGridView(
                        controller: controller,
                        contentWidth: contentWidth,
                        horizontalPadding: horizontalPadding,
                        onChooseFolder: { showFolderPicker = true },
                        onOpenTracklist: { activeSheet = .tracklist },
                        onOpenSettings: { activeSheet = .settings }
                    ) { newLeadIn, newTileHeight in
                        gridLeadIn = newLeadIn
                        firstRowTileHeight = newTileHeight
                    }
                }
                .frame(maxWidth: maxColumnWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 132)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
            .onScrollGeometryChange(for: IOSScrollMetrics.self) { geometry in
                IOSScrollMetrics(
                    offset: geometry.contentOffset.y + geometry.contentInsets.top,
                    topInset: geometry.contentInsets.top,
                    containerSize: geometry.containerSize
                )
            } action: { _, newMetrics in
                scrollOffset = newMetrics.offset
                topContentInset = newMetrics.topInset
                if newMetrics.containerSize.width > 0 {
                    viewportWidth = newMetrics.containerSize.width
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !isEmptyLocalAudio {
                    IOSNowPlayingBarView(controller: controller) {
                        activeSheet = .tracklist
                    }
                }
            }
            .background {
                ZStack {
                    LoadscreenCarouselView(
                        urls: controller.loadscreenURLs,
                        isPlaying: controller.isPlaying,
                        blurAnchorY: firstRowTopY,
                        firstRowTileHeight: firstRowTileHeight,
                        framingMode: .adaptiveMirroredFill
                    )
                    BackdropFilmVeilView()
                }
                .ignoresSafeArea()
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("Leonida FM")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(.white)
                        .fixedSize()
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItemGroup(placement: .topBarTrailing) {
                    sortMenu(strings: s)

                    Button {
                        IOSHaptics.lightImpact()
                        activeSheet = .settings
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(Color.primary)
                    }
                    .accessibilityLabel(s.settingsGeneralSection)
                }
            }
        }
        .tint(.pink)
        .background(Color.black.ignoresSafeArea())
        .fileImporter(
            isPresented: $showFolderPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            IOSHaptics.lightImpact()
            controller.selectLibraryFolder(url)
        }
        .sheet(item: $activeSheet) { route in
            switch route {
            case .settings:
                IOSSettingsSheet(controller: controller)
            case .tracklist:
                IOSTracklistSheet(controller: controller)
            }
        }
    }

    @ViewBuilder
    private func sortMenu(strings s: RadioStrings) -> some View {
        let isFilteredOrSorted = controller.selectedTab != .all || controller.sortOrder != .featured

        Menu {
            Section(s.toolbarPickerLabel) {
                Picker(s.toolbarPickerLabel, selection: $controller.selectedTab) {
                    ForEach(StationTab.allCases) { tab in
                        Text(s.tabTitle(tab)).tag(tab)
                    }
                }
                .pickerStyle(.inline)
            }

            Section(s.sortButtonTooltip) {
                Picker(s.sortButtonTooltip, selection: $controller.sortOrder) {
                    ForEach(StationSortOrder.allCases) { order in
                        Text(s.sortOrderTitle(order)).tag(order)
                    }
                }
                .pickerStyle(.inline)
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .foregroundStyle(isFilteredOrSorted ? Color.pink : Color.primary)
        }
        .menuIndicator(.hidden)
        .accessibilityLabel(s.sortButtonTooltip)
    }
}
