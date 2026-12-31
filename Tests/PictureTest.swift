import Foundation

@main
struct PictureTest {
    static func main() {
        func draw(_ level: Double?, fullColor: Bool = true) -> [String] {
            Picture(Reply(message: "", label: "Until 3:05 PM", title: "1h 12m", level: level, color: [184, 115, 64]), fullColor: fullColor).lines
        }
        /// What is left without the colors.
        func plain(_ lines: [String]) -> [String] { lines.map { $0.replacing(#/\u{1B}\[[0-9;]*m/#, with: "") } }

        for level in [nil, 0, 0.4, 1] as [Double?] {
            let lines = plain(draw(level))
            precondition(lines.count == 8 && lines[4].hasSuffix("    Until 3:05 PM") && lines[5].hasSuffix("    1h 12m"))
            precondition(lines[4].count == 38 && lines[0].contains("█") == (level != nil))
        }
        let coffee = "2;184;115;64", foam = "2;228;193;161"
        precondition(!draw(nil).joined().contains("8;2;"), "An empty cup has no coffee")
        precondition(draw(0).joined().contains(foam) && !draw(0).joined().contains(coffee), "Only foam is left at the end")
        precondition(draw(1)[3].contains(foam) && draw(1)[3].contains("▀") && draw(1)[4].contains(coffee), "A full cup reaches the rim")
        precondition(Set([0, 0.2, 0.4, 0.6, 0.8, 1].map { draw($0).joined() }).count == 6)
        precondition(!draw(1, fullColor: false).joined().contains("8;2;"))
        precondition(Picture.nearest([184, 115, 64]) == 130 && Picture.nearest([228, 193, 161]) == 180, "Coffee is brown and foam is cream")
        precondition(Picture.nearest([51, 140, 237]) == 32 && Picture.nearest([142, 142, 147]) == 245)
        let reply = try! JSONDecoder().decode(Reply.self, from: JSONEncoder().encode(Reply.off))
        precondition(reply.worked && reply.level == nil && reply.title == "Off")
        print("Drawing the cup passed.")
    }
}
