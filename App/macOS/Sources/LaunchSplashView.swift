import SwiftUI

struct LaunchSplashView: View {
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false
    @State private var radioPopped = false
    @State private var palmSway = false
    @State private var isExiting = false

    private var radioScale: CGFloat {
        if isExiting {
            return reduceMotion ? 1.0 : 1.24
        }
        if radioPopped || reduceMotion {
            return 1.0
        }
        return 0.72
    }

    private var radioOpacity: Double {
        if isExiting {
            return 0.0
        }
        if radioPopped || reduceMotion {
            return 1.0
        }
        return 0.0
    }

    private var radioOffsetY: CGFloat {
        if radioPopped || isExiting || reduceMotion {
            return 0.0
        }
        return 10.0
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let minSide = min(size.width, size.height)
            let maxSide = max(size.width, size.height)
            let palmCanvas = min(maxSide * 0.78, max(minSide * 1.26, 460))
            // Keep the straight outer cut edges of the traced palm SVGs safely beyond the
            // screen edges even at maximum rotation sway.
            let cornerBleed = palmCanvas * 0.048
            let radioCanvas = min(max(minSide * 0.46, 172), 290)
            let palmColor = Color(.displayP3, red: 0.155, green: 0.028, blue: 0.28, opacity: 0.28)

            ZStack {
                LinearGradient(
                    colors: [
                        Color(.displayP3, red: 0.12596, green: 0.21666, blue: 0.66768, opacity: 1.0),
                        Color(.displayP3, red: 0.76855, green: 0.36469, blue: 0.56520, opacity: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                RadialGradient(
                    colors: [
                        Color(.displayP3, red: 0.96, green: 0.80, blue: 0.92, opacity: 0.18),
                        .clear
                    ],
                    center: .center,
                    startRadius: 12,
                    endRadius: radioCanvas * 1.35
                )
                .scaleEffect(radioPopped || reduceMotion ? 1.08 : 0.76)

                Group {
                    Image("LaunchPalmTopRight")
                        .resizable()
                        .renderingMode(.template)
                        .aspectRatio(contentMode: .fit)
                        .foregroundStyle(palmColor)
                        .frame(width: palmCanvas, height: palmCanvas)
                        .scaleEffect(isExiting ? 1.12 : 1.0, anchor: .topTrailing)
                        .rotationEffect(
                            .degrees(reduceMotion ? 0 : (palmSway ? 1.8 : -1.8)),
                            anchor: .topTrailing
                        )
                        .offset(x: cornerBleed, y: -cornerBleed)
                        .shadow(color: .black.opacity(0.22), radius: 12, y: 4)
                        .frame(width: size.width, height: size.height, alignment: .topTrailing)

                    Image("LaunchPalmBottomLeft")
                        .resizable()
                        .renderingMode(.template)
                        .aspectRatio(contentMode: .fit)
                        .foregroundStyle(palmColor)
                        .frame(width: palmCanvas, height: palmCanvas)
                        .scaleEffect(isExiting ? 1.12 : 1.0, anchor: .bottomLeading)
                        .rotationEffect(
                            .degrees(reduceMotion ? 0 : (palmSway ? -1.8 : 1.8)),
                            anchor: .bottomLeading
                        )
                        .offset(x: -cornerBleed, y: cornerBleed)
                        .shadow(color: .black.opacity(0.22), radius: 12, y: 4)
                        .frame(width: size.width, height: size.height, alignment: .bottomLeading)
                }
                .opacity(isExiting ? 0.0 : 1.0)

                Image("LaunchRadioGlyph")
                    .resizable()
                    .renderingMode(.template)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: radioCanvas, height: radioCanvas)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(.displayP3, red: 0.92029, green: 0.96071, blue: 0.92368, opacity: 0.96),
                                Color(.displayP3, red: 0.86874, green: 0.91482, blue: 0.87260, opacity: 0.62)
                            ],
                            startPoint: UnitPoint(x: 0.5, y: 0.0),
                            endPoint: UnitPoint(x: 0.85, y: 1.0)
                        )
                    )
                    .shadow(color: .white.opacity(0.22), radius: 1, y: -1)
                    .shadow(
                        color: Color(.displayP3, red: 0.12, green: 0.04, blue: 0.26, opacity: 0.42),
                        radius: 22,
                        y: 12
                    )
                    .scaleEffect(radioScale)
                    .opacity(radioOpacity)
                    .offset(y: radioOffsetY)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .opacity(isExiting ? 0.0 : 1.0)
        .ignoresSafeArea()
        .allowsHitTesting(!isExiting)
        .accessibilityHidden(true)
        .task {
            guard !hasAppeared else { return }
            hasAppeared = true

            if reduceMotion {
                radioPopped = true
                try? await Task.sleep(nanoseconds: 450_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.25)) {
                    isExiting = true
                }
                try? await Task.sleep(nanoseconds: 280_000_000)
                guard !Task.isCancelled else { return }
                onFinished()
                return
            }

            withAnimation(.easeInOut(duration: 1.45)) {
                palmSway = true
            }

            try? await Task.sleep(nanoseconds: 60_000_000)
            guard !Task.isCancelled else { return }

            withAnimation(.spring(response: 0.56, dampingFraction: 0.58, blendDuration: 0)) {
                radioPopped = true
            }

            try? await Task.sleep(nanoseconds: 780_000_000)
            guard !Task.isCancelled else { return }

            withAnimation(.easeInOut(duration: 0.36)) {
                isExiting = true
            }

            try? await Task.sleep(nanoseconds: 380_000_000)
            guard !Task.isCancelled else { return }
            onFinished()
        }
    }
}
