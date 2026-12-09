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

    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.backgroundColor = .clear
        picker.prioritizesVideoDevices = prioritizesVideoDevices
        picker.setContentHuggingPriority(.required, for: .horizontal)
        picker.setContentHuggingPriority(.required, for: .vertical)
        apply(to: picker)
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        apply(to: uiView)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: AVRoutePickerView, context: Context) -> CGSize? {
        CGSize(width: buttonSize, height: buttonSize)
    }

    private func apply(to picker: AVRoutePickerView) {
        picker.tintColor = tintColor
        picker.activeTintColor = activeTintColor
        picker.prioritizesVideoDevices = prioritizesVideoDevices
    }
}
