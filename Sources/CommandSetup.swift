import Foundation

/// Makes the `cappuccino` command work in Terminal and over SSH, with nothing to set up and no password.
enum CommandSetup {
    private static let key = "commandFolder"

    /// Adds the command's folder to the end of the PATH in ~/.zshenv. Happens once, so deleting the line keeps it gone,
    /// and only for an app in an Applications folder, because anywhere else may be temporary.
    static func run(app: URL = Bundle.main.bundleURL, home: URL = .homeDirectory, settings: UserDefaults = .standard) {
        let places = ["/Applications", home.appending(path: "Applications").path]
        let folder = app.appending(path: "Contents/Helpers").path
        guard places.contains(app.deletingLastPathComponent().path), settings.string(forKey: key) != folder else { return }
        let file = home.appending(path: ".zshenv")
        do {
            // Added to the file in place, never rewritten, so nothing already in it can be lost.
            if !FileManager.default.fileExists(atPath: file.path) { try Data().write(to: file, options: .withoutOverwriting) }
            let handle = try FileHandle(forUpdating: file)
            defer { try? handle.close() }
            let current = try handle.readToEnd() ?? Data()
            if current.range(of: Data(folder.utf8)) == nil {
                let gap = current.isEmpty || current.last == UInt8(ascii: "\n") ? "" : "\n"
                try handle.write(contentsOf: Data("\(gap)export PATH=\"$PATH:\(folder)\" # Added by Cappuccino\n".utf8))
            }
            settings.set(folder, forKey: key)
        } catch {}
    }
}
