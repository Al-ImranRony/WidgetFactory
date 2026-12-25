import SwiftUI
import WidgetFactoryCore

/// Names and fonts used by both the app and the widgets.
enum Brand {
    static let title = "DAILY DO"
    static let fontName = "BalooBhai-Regular"
}

extension Font {
    /// The rounded display face used for the app's name and large numbers. Scales with Dynamic Type.
    static func brand(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(Brand.fontName, size: size, relativeTo: style)
    }
}

/// A circular progress indicator with content in the middle.
struct ProgressRing<Label: View>: View {
    let fraction: Double
    var lineWidth: CGFloat = 10
    var tint: Color = .accentColor
    var track: Color = Color.secondary.opacity(0.2)
    @ViewBuilder var label: Label

    private var clamped: Double { min(max(fraction, 0), 1) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                // A zero-length stroke with round caps would still draw a dot.
                .opacity(clamped > 0 ? 1 : 0)
                .animation(.smooth, value: clamped)
            label
        }
        .padding(lineWidth / 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue(Text(clamped, format: .percent.precision(.fractionLength(0))))
    }
}

/// A list's SF Symbol on a rounded, coloured tile.
struct IconBadge: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}
