import AppKit

/// A cappuccino cup on a saucer, drawn in a 22 by 18 box.
enum Mark {
    static let color = NSColor(srgbRed: 0.72, green: 0.45, blue: 0.25, alpha: 1)
    static let tile = [
        NSColor(srgbRed: 0.3, green: 0.16, blue: 0.1, alpha: 1),
        NSColor(srgbRed: 0.52, green: 0.29, blue: 0.17, alpha: 1),
        NSColor(srgbRed: 0.8, green: 0.54, blue: 0.32, alpha: 1),
    ]

    /// A wide rim and a round belly. The rim is at the rect's smallest y.
    static func bowl(in rect: CGRect) -> CGPath {
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y) }
        let path = CGMutablePath()
        path.move(to: at(0.04, 0))
        path.addLine(to: at(0.96, 0))
        path.addQuadCurve(to: at(1, 0.07), control: at(1, 0))
        path.addCurve(to: at(0.64, 1), control1: at(1, 0.62), control2: at(0.86, 1))
        path.addLine(to: at(0.36, 1))
        path.addCurve(to: at(0, 0.07), control1: at(0.14, 1), control2: at(0, 0.62))
        path.addQuadCurve(to: at(0.04, 0), control: at(0, 0))
        path.closeSubpath()
        return path
    }

    static func handle(on bowl: CGRect) -> CGPath {
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: bowl.minX + bowl.width * x, y: bowl.minY + bowl.height * y) }
        let path = CGMutablePath()
        path.move(to: at(0.99, 0.17))
        path.addCurve(to: at(0.93, 0.62), control1: at(1.33, 0.07), control2: at(1.27, 0.64))
        return path
    }

    /// Everything but the bowl, with the even-odd rule. Keeps the handle's round ends from showing inside the cup.
    static func outside(_ bowl: CGRect) -> CGPath {
        let path = CGMutablePath()
        path.addRect(bowl.insetBy(dx: -bowl.width, dy: -bowl.height))
        path.addPath(Self.bowl(in: bowl))
        return path
    }

    static func draw(_ color: NSColor) { draw(color, level: 0.62) }

    /// `level` is how full the cup is, from 0 to 1. Nil draws an empty cup. `coffee` is the color inside, if not the same.
    static func draw(_ color: NSColor, level: Double?, coffee: NSColor? = nil) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        // Turned over, so that the rim is at the top.
        context.translateBy(x: 0, y: 18)
        context.scaleBy(x: 1, y: -1)
        context.setStrokeColor(color.cgColor)
        context.setFillColor(color.cgColor)
        context.setLineWidth(1.7)
        context.setLineJoin(.round)
        context.setLineCap(.round)
        let rect = CGRect(x: 1.9, y: 3, width: 14.4, height: 9.6)
        if let level {
            context.saveGState()
            context.addPath(bowl(in: rect))
            context.clip()
            let height = 1.8 + 6.4 * level
            context.setFillColor((coffee ?? color).cgColor)
            context.fill(CGRect(x: 0, y: rect.maxY - height, width: 22, height: height))
            context.restoreGState()
        }
        context.saveGState()
        context.addPath(outside(rect))
        context.clip(using: .evenOdd)
        context.addPath(handle(on: rect))
        context.strokePath()
        context.restoreGState()
        context.addPath(bowl(in: rect))
        context.move(to: CGPoint(x: 2.6, y: 15.9))
        context.addLine(to: CGPoint(x: 15.6, y: 15.9))
        context.strokePath()
        context.restoreGState()
    }

    /// With `coffee`, the drink is in color. Otherwise the whole icon matches the menu bar.
    static func menuIcon(level: Double?, coffee: NSColor? = nil) -> NSImage {
        let image = NSImage(size: NSSize(width: 21, height: 18), flipped: false) { _ in
            draw(coffee == nil ? .black : .labelColor.withAlphaComponent(1), level: level, coffee: coffee)
            return true
        }
        image.isTemplate = coffee == nil
        return image
    }
}
