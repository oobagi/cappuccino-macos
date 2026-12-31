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

/// Draws the cup for a person, or prints one plain line for a script, a small window or a terminal without color.
func show(_ reply: Reply) {
    let settings = ProcessInfo.processInfo.environment
    var window = winsize()
    let picture = Picture(reply, fullColor: ["truecolor", "24bit"].contains(settings["COLORTERM"] ?? ""))
    // Some terminals don't say how wide they are, which reads as 0.
    let fits = isatty(STDOUT_FILENO) == 1 && ioctl(STDOUT_FILENO, TIOCGWINSZ, &window) == 0 && (window.ws_col == 0 || window.ws_col >= picture.width)
        && !["", "dumb"].contains(settings["TERM"] ?? "")
    let draws = (fits || isWholeSSHCommand()) && settings["NO_COLOR", default: ""].isEmpty
    print(draws ? "\n" + picture.lines.joined(separator: "\n") + "\n" : reply.message)
}

/// Whether SSH was asked for just this, like `ssh mac cappuccino`. It gives such a command no terminal, but a person is most likely looking.
/// The shell then hands over to the command, so SSH itself is what started it. In a script or a pipe, that is still the shell.
func isWholeSSHCommand() -> Bool {
    var parent = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var question = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getppid()]
    guard isatty(STDOUT_FILENO) == 0, sysctl(&question, 4, &parent, &size, nil, 0) == 0, size > 0 else { return false }
    return withUnsafeBytes(of: parent.kp_proc.p_comm) { $0.starts(with: Array("sshd".utf8)) }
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
        show(.off)
        exit(0)
    }
    connection = openApp()
}
guard let connection else { fail("Couldn’t open Cappuccino. Someone has to be logged in on this Mac.") }

CommandSocket.limitWait(connection)
try? connection.write(contentsOf: Data((text.isEmpty ? "status" : text).utf8))
shutdown(connection.fileDescriptor, SHUT_WR)
guard let data = try? connection.readToEnd(), let reply = try? JSONDecoder().decode(Reply.self, from: data)
else { fail("Cappuccino didn’t answer. Try again.") }
if reply.worked { show(reply) } else { fail(reply.message) }
