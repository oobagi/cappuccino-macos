import SwiftUI

/// The cup from the app's icon. It drains as time runs out, and steams while the Mac is awake.
struct Cup: View {
    var level: Double
    var active: Bool
    @Environment(\.accent) private var accent
    @Environment(\.colorScheme) private var scheme

    static let size = CGSize(width: 66, height: 58)

    var body: some View {
        // Solid, because the parts of the outline overlap.
        let line = scheme == .dark ? Color(white: 0.9) : Color(white: 0.17)
        let bowl = CGRect(x: 2, y: 16, width: 48, height: 31)
        ZStack(alignment: .topLeading) {
            Steam().stroke(line.opacity(0.45), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                .frame(width: 18, height: 10).offset(x: bowl.midX - 9, y: 1)
                .opacity(active ? 1 : 0)
            ZStack(alignment: .bottom) {
                line.opacity(0.1)
                VStack(spacing: 0) {
                    Rectangle().fill(foam).frame(height: 4)
                    Rectangle().fill(accent)
                }
                .frame(height: active ? 6 + 21 * min(1, max(0, level)) : 0, alignment: .top).clipped()
            }
            .frame(width: bowl.width, height: bowl.height).clipShape(Bowl()).offset(x: bowl.minX, y: bowl.minY)
            Path(Mark.handle(on: bowl)).stroke(line, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            Bowl().stroke(line, style: StrokeStyle(lineWidth: 4, lineJoin: .round))
                .frame(width: bowl.width, height: bowl.height).offset(x: bowl.minX, y: bowl.minY)
            Capsule().fill(line).frame(width: bowl.width, height: 4).offset(x: bowl.minX, y: 53)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .animation(.smooth(duration: 0.35), value: active)
        .animation(.smooth(duration: 0.35), value: level)
    }

    private var foam: Color {
        let cream = NSColor(hex: 0xFFF1DC)
        return Color(nsColor: NSColor(accent).usingColorSpace(.sRGB)?.blended(withFraction: 0.62, of: cream) ?? cream)
    }
}

private struct Bowl: Shape {
    func path(in rect: CGRect) -> Path { Path(Mark.bowl(in: rect)) }
}

private struct Steam: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (x, share) in [(rect.minX, 0.7), (rect.midX, 1), (rect.maxX, 0.7)] {
            let height = rect.height * share, top = rect.maxY - height
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addCurve(to: CGPoint(x: x, y: top), control1: CGPoint(x: x - 4, y: rect.maxY - height * 0.4), control2: CGPoint(x: x + 4, y: top + height * 0.4))
        }
        return path
    }
}

/// Every time in one bar, filled up to the time left. Click a time, or drag to any time between.
struct PourBar: View {
    var times: [TimeInterval]
    var level: Double
    /// The time under the pointer while dragging, and nil afterwards. Infinity means until stopped.
    @Binding var pouring: TimeInterval?
    var start: (TimeInterval) -> Void
    @Environment(\.accent) private var accent
    @State private var hovered: Int?

    var body: some View {
        let stops = times + [.infinity]
        GeometryReader { box in
            let column = box.size.width / CGFloat(stops.count)
            ZStack(alignment: .leading) {
                Rectangle().fill(.primary.opacity(0.07))
                Rectangle().fill(accent.opacity(0.75)).frame(width: box.size.width * level)
                HStack(spacing: 0) {
                    ForEach(Array(stops.enumerated()), id: \.offset) { index, time in
                        Text(time == .infinity ? "∞" : shortTime(time))
                            .font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 2)
                            .frame(width: column, height: box.size.height)
                            .background(.primary.opacity(hovered == index && pouring == nil ? 0.1 : 0))
                            .accessibilityElement().accessibilityLabel(time == .infinity ? "Until you stop it" : shortTime(time))
                            .accessibilityAddTraits(.isButton).accessibilityAction { start(time) }
                    }
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case .active(let point) = phase { hovered = min(stops.count - 1, max(0, Int(point.x / column))) } else { hovered = nil }
            }
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    if pouring != nil || abs(drag.translation.width) > 3 { pouring = Pour.time(drag.location.x / box.size.width, times: times) }
                }
                .onEnded { drag in
                    start(pouring ?? stops[min(stops.count - 1, max(0, Int(drag.location.x / column)))])
                    pouring = nil
                })
        }
        .frame(height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .animation(pouring == nil ? .smooth(duration: 0.35) : nil, value: level)
    }
}
