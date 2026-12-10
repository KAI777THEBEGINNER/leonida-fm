import AVKit
import SwiftUI
import UIKit

/// Thin `UIViewRepresentable` wrapper around `AVRoutePickerView` so the AirPlay / Bluetooth
/// output picker looks native inside the dark Liquid Glass surfaces.
struct IOSAudioRoutePickerView: UIViewRepresentable {
    var tintColor: UIColor = .white
    var activeTintColor: UIColor = .systemPink
    var prioritizesVideoDevices: Bool = false
    var buttonSize: CGFloat = 30
    var isGlyphHidden: Bool = false

    func makeUIView(context: Context) -> CenteredRoutePickerView {
        let picker = CenteredRoutePickerView()
        picker.backgroundColor = .clear
        picker.clipsToBounds = true
        picker.contentMode = .center
        picker.prioritizesVideoDevices = prioritizesVideoDevices
        picker.setContentHuggingPriority(.required, for: .horizontal)
        picker.setContentHuggingPriority(.required, for: .vertical)
        apply(to: picker)
        return picker
    }

    func updateUIView(_ uiView: CenteredRoutePickerView, context: Context) {
        apply(to: uiView)
        uiView.setNeedsLayout()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: CenteredRoutePickerView, context: Context) -> CGSize? {
        CGSize(width: buttonSize, height: buttonSize)
    }

    private func apply(to picker: CenteredRoutePickerView) {
        picker.alpha = isGlyphHidden ? 0.015 : 1.0
        picker.tintColor = isGlyphHidden ? .clear : tintColor
        picker.activeTintColor = isGlyphHidden ? .clear : activeTintColor
        picker.prioritizesVideoDevices = prioritizesVideoDevices
    }
}

final class CenteredRoutePickerView: AVRoutePickerView {
    override func layoutSubviews() {
        super.layoutSubviews()
        let centerPoint = CGPoint(x: bounds.midX, y: bounds.midY)
        for subview in subviews {
            subview.center = centerPoint
        }
    }
}
