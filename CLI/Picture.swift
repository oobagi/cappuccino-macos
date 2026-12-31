import Foundation

/// The cup from the panel, drawn for a terminal. Each character holds two pixels, one above the other.
struct Picture {
    let lines: [String]
    /// How many columns it needs.
    let width: Int

    private static let steam = [
        "   s   s   s        ",
        "   s   s   s        ",
        "    s   s   s       ",
        "    s   s   s       ",
        "                    ",
        "                    ",
    ]
    /// "o" is the outline and "." is where the coffee goes.
    private static let cup = [
        "ooooooooooooooo     ",
        "o.............oooo  ",
        "o.............o   o ",
        "o.............o   o ",
        "o.............o  oo ",
        " o...........oooo   ",
        " oo.........oo      ",
        "   ooooooooo        ",
        "                    ",
        "  ooooooooooo       ",
    ]
    /// Rows of the cup that can have coffee in them.
    private static let inside = 6

    init(_ reply: Reply, fullColor: Bool) {
        // Always a bit of coffee while awake, like in the panel.
        let height = reply.level.map { 1 + Int((min(1, max(0, $0)) * Double(Self.inside - 1)).rounded()) } ?? 0
        let steam = height > 0 ? Self.steam : Self.steam.map { _ in String(repeating: " ", count: 20) }
        let cup = Self.cup.enumerated().map { row, pixels in
            let fromBottom = Self.inside - row + 1
            return pixels.replacingOccurrences(of: ".", with: fromBottom == height ? "f" : fromBottom < height ? "c" : " ")
        }
        let rows = (steam + cup).map(Array.init)

        let coffee = reply.color.count == 3 ? reply.color : [184, 115, 64]
        let foam = zip(coffee, [255, 241, 220]).map { Int((Double($0) + 0.62 * Double($1 - $0)).rounded()) }
        let code = { fullColor ? "2;" + $0.map(String.init).joined(separator: ";") : "5;\(Self.nearest($0))" }
        let colors: [Character: String] = ["c": code(coffee), "f": code(foam)]

        let text = [4: "\u{1B}[2m\(reply.label)\u{1B}[0m", 5: "\u{1B}[1m\(reply.title)\u{1B}[0m"]
        lines = stride(from: 0, to: rows.count, by: 2).map { row in
            " " + zip(rows[row], rows[row + 1]).map { Self.pixels($0, $1, colors) }.joined() + (text[row / 2].map { "    " + $0 } ?? "")
        }
        width = 25 + max(reply.label.count, reply.title.count)
    }

    /// The outline uses the terminal's own text color, so it shows on any background.
    private static func pixels(_ top: Character, _ bottom: Character, _ colors: [Character: String]) -> String {
        if top == " ", bottom == " " { return " " }
        let reset = "\u{1B}[0m"
        switch (colors[top], colors[bottom]) {
        case (nil, nil):
            let block = top == " " ? "▄" : bottom == " " ? "▀" : "█"
            return top == "s" || bottom == "s" ? "\u{1B}[2m\(block)\(reset)" : block
        case (let over?, nil):
            return bottom == " " ? "\u{1B}[38;\(over)m▀\(reset)" : "\u{1B}[48;\(over)m▄\(reset)"
        case (nil, let under?):
            return top == " " ? "\u{1B}[38;\(under)m▄\(reset)" : "\u{1B}[48;\(under)m▀\(reset)"
        case (let over?, let under?):
            return "\u{1B}[38;\(over);48;\(under)m▀\(reset)"
        }
    }

    /// The closest of the 256 colors every terminal has. Hue counts more than brightness, so that coffee stays brown.
    static func nearest(_ color: [Int]) -> Int {
        let steps = [0, 95, 135, 175, 215, 255]
        var colors: [[Int]] = []
        for red in steps { for green in steps { for blue in steps { colors.append([red, green, blue]) } } }
        for gray in 0..<24 { colors.append([Int](repeating: 8 + 10 * gray, count: 3)) }
        let wanted = perceived(color)
        let distances = colors.map { other -> Double in
            let seen = perceived(other)
            return pow(seen.light - wanted.light, 2) + 4 * (pow(seen.a - wanted.a, 2) + pow(seen.b - wanted.b, 2))
        }
        // The first 16 are the terminal's own, and can look like anything.
        return 16 + distances.indices.min { distances[$0] < distances[$1] }!
    }

    /// The color in Oklab, where distances match what people see.
    private static func perceived(_ color: [Int]) -> (light: Double, a: Double, b: Double) {
        let linear = color.map { value -> Double in
            let share = Double(value) / 255
            return share <= 0.04045 ? share / 12.92 : pow((share + 0.055) / 1.055, 2.4)
        }
        let red = linear[0], green = linear[1], blue = linear[2]
        let l = cbrt(0.4122214708 * red + 0.5363325363 * green + 0.0514459929 * blue)
        let m = cbrt(0.2119034982 * red + 0.6806995451 * green + 0.1073969566 * blue)
        let s = cbrt(0.0883024619 * red + 0.2817188376 * green + 0.6299787005 * blue)
        return (0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7825717662 * m - 0.808675766 * s)
    }
}
