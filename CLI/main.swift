import Foundation

let usage = """
    Keeps this Mac awake.

      cappuccino 2h     for a while, like 45m or 1h 30m
      cappuccino on     until you turn it off
      cappuccino off    let it sleep again
      cappuccino        see how long is left
    """

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let text = CommandLine.arguments.dropFirst().joined(separator: " ")
if ["help", "-h", "--help"].contains(text) {
    print(usage)
    exit(0)
}
guard let command = Command(text) else { fail("Can’t read “\(text)”. Times go up to 7 days.\n\n\(usage)") }

func reach() -> FileHandle? { CommandSocket.open(connect) }

/// Opens the app this command is inside of, in the background, and waits for it to be ready.
func openApp() -> FileHandle? {
    guard let me = Bundle.main.executableURL?.resolvingSymlinksInPath() else { return nil }
    let app = me.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let open = Process()
    open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    open.arguments = ["-g", app.path]
    open.standardError = FileHandle.nullDevice
    guard (try? open.run()) != nil else { return nil }
    open.waitUntilExit()
    guard open.terminationStatus == 0 else { return nil }
    for _ in 0..<100 {
        if let found = reach() { return found }
        usleep(100_000)
    }
    return nil
}

var connection = reach()
if connection == nil {
    guard case .start = command else {
        print("Off. Your Mac can sleep.")
        exit(0)
    }
    connection = openApp()
}
guard let connection else { fail("Couldn’t open Cappuccino. Someone has to be logged in on this Mac.") }

CommandSocket.limitWait(connection)
try? connection.write(contentsOf: Data((text.isEmpty ? "status" : text).utf8))
shutdown(connection.fileDescriptor, SHUT_WR)
guard let data = try? connection.readToEnd(), data.count > 2 else { fail("Cappuccino didn’t answer. Try again.") }
let reply = String(decoding: data, as: UTF8.self)
let message = String(reply.dropFirst(2))
if reply.hasPrefix("0") { print(message) } else { fail(message) }
