import SwiftUI

extension View {
    /// Light, translucent group on the glass window.
    func card() -> some View { modifier(CardStyle()) }
}

private struct CardStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            // White in both modes: a dark tint would look like a black box on the glass.
            .background(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.45), in: shape)
            .overlay(shape.strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.5), lineWidth: 0.5))
    }
}

/// Soft capsule button. The window is already glass, and glass on glass turns dark.
struct SoftButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 11)
            .frame(height: 26)
            .background(Color.primary.opacity(configuration.isPressed ? 0.2 : 0.1), in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.4)
    }
}

/// The newest value sits at the right edge. Until two minutes have passed, the left side stays empty.
struct Sparkline: View {
    let values: [Double]
    let color: Color
    /// Top of the scale; the largest value when nil.
    var maximum: Double?

    var body: some View {
        ZStack {
            LineShape(values: values, maximum: maximum, isFilled: true)
                .fill(LinearGradient(colors: [color.opacity(0.35), color.opacity(0.02)], startPoint: .top, endPoint: .bottom))
            LineShape(values: values, maximum: maximum, isFilled: false)
                .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

private struct LineShape: Shape {
    let values: [Double]
    let maximum: Double?
    let isFilled: Bool

    func path(in rect: CGRect) -> Path {
        guard values.count > 1 else { return Path() }
        let top = max(maximum ?? values.max() ?? 1, 1)
        let step = rect.width / CGFloat(max(AppModel.historyLength, values.count) - 1)
        let start = rect.maxX - step * CGFloat(values.count - 1)
        let points = values.enumerated().map { index, value in
            CGPoint(x: start + CGFloat(index) * step, y: rect.maxY - rect.height * CGFloat(min(value / top, 1)))
        }
        var path = Path()
        path.addLines(points)
        if isFilled {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: start, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

/// One bar per value; the newest is highlighted.
struct Bars: View {
    let values: [Double]
    let color: Color
    var maximum: Double?

    var body: some View {
        GeometryReader { geometry in
            let top = max(maximum ?? values.max() ?? 1, 1)
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(color.opacity(index == values.count - 1 ? 1 : 0.45))
                        .frame(height: max(geometry.size.height * CGFloat(min(value / top, 1)), 3))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

struct Meter: View {
    let fraction: Double
    let color: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.1))
                Capsule().fill(color).frame(width: max(geometry.size.width * CGFloat(min(max(fraction, 0), 1)), 5))
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

struct InfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value).fontWeight(.medium).monospacedDigit()
        }
        .lineLimit(1)
    }
}
