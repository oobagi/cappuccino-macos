import Foundation

@main
struct CommandSetupTest {
    static func main() throws {
        let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let suite = "cappuccino-test-\(UUID().uuidString)"
        let settings = UserDefaults(suiteName: suite)!
        defer {
            try? FileManager.default.removeItem(at: home)
            settings.removePersistentDomain(forName: suite)
        }
        let file = home.appending(path: ".zshenv")
        let app = URL(fileURLWithPath: "/Applications/Cappuccino.app")
        let line = "export PATH=\"$PATH:/Applications/Cappuccino.app/Contents/Helpers\" # Added by Cappuccino\n"
        func text() -> String? { try? String(contentsOf: file, encoding: .utf8) }

        CommandSetup.run(app: URL(fileURLWithPath: "/tmp/Cappuccino.app"), home: home, settings: settings)
        precondition(text() == nil)
        // No line break at the end, like many people's files.
        try "export A=1".write(to: file, atomically: true, encoding: .utf8)
        CommandSetup.run(app: app, home: home, settings: settings)
        precondition(text() == "export A=1\n" + line)
        CommandSetup.run(app: app, home: home, settings: settings)
        precondition(text() == "export A=1\n" + line)
        // Deleting the line keeps it gone.
        try "export A=1\n".write(to: file, atomically: true, encoding: .utf8)
        CommandSetup.run(app: app, home: home, settings: settings)
        precondition(text() == "export A=1\n")
        // Starts the file if there isn't one, and doesn't add a line that is already there.
        try FileManager.default.removeItem(at: file)
        settings.removePersistentDomain(forName: suite)
        CommandSetup.run(app: app, home: home, settings: settings)
        settings.removePersistentDomain(forName: suite)
        CommandSetup.run(app: app, home: home, settings: settings)
        precondition(text() == line)
        // Moved to the other Applications folder.
        CommandSetup.run(app: home.appending(path: "Applications/Cappuccino.app"), home: home, settings: settings)
        precondition(text()!.contains(home.path + "/Applications/Cappuccino.app/Contents/Helpers\""))
        print("Setting up the command passed.")
    }
}
