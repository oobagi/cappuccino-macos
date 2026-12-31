import Foundation

/// What the `cappuccino` command can ask for. The app and the command are both built from this file.
enum Command: Equatable {
    case status, off
    /// Nil means until stopped.
    case start(TimeInterval?)

    /// Reads "on", "off", "status" or one time, like "2h" or "1h 30m". Nothing at all means status.
    init?(_ text: String) {
        switch text.lowercased() {
        case "", "status": self = .status
        case "on": self = .start(nil)
        case "off": self = .off
        default:
            guard !text.contains(","), let time = parseTimes(text).first else { return nil }
            self = .start(time)
        }
    }
}

/// What the app answers.
struct Reply: Codable {
    var worked = true
    /// Everything in one sentence, for scripts and small windows.
    var message: String
    /// The two lines beside the cup.
    var label = "", title = ""
    /// How full the cup is, from 0 to 1. Nil while the Mac can sleep.
    var level: Double?
    /// Red, green and blue of the coffee, from 0 to 255.
    var color: [Int] = []

    static let off = Reply(message: "Off. Your Mac can sleep.", label: "Your Mac can sleep", title: "Off")
}

/// Where the command reaches the app. A socket file works over SSH, where most ways to talk to an open app don't.
enum CommandSocket {
    static let file = URL.applicationSupportDirectory.appending(path: "Cappuccino/command.sock")

    /// Makes a socket and hands it to `bind` or `connect`. Nil if that fails.
    static func open(_ attach: (Int32, UnsafePointer<sockaddr>, socklen_t) -> Int32) -> FileHandle? {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let path = file.path.utf8
        guard path.count < MemoryLayout.size(ofValue: address.sun_path) else { return nil }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path) }
        let number = socket(AF_UNIX, SOCK_STREAM, 0)
        guard number >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: number, closeOnDealloc: true)
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { attach(number, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        return result == 0 ? handle : nil
    }

    /// Gives up on a stuck other end after a few seconds.
    static func limitWait(_ handle: FileHandle) {
        // Otherwise writing to an end that has already gone, like after Ctrl-C, would quit this program.
        // The setting for a single socket isn't enough, because macOS refuses it once the other end is gone.
        signal(SIGPIPE, SIG_IGN)
        var wait = timeval(tv_sec: 5, tv_usec: 0)
        setsockopt(handle.fileDescriptor, SOL_SOCKET, SO_RCVTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
    }
}
