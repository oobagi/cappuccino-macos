import Foundation

/// Answers the `cappuccino` command while the app is open.
final class CommandServer {
    private let source: DispatchSourceRead

    /// Replies are "0" if it worked or "1" if it didn't, a space, and what to print.
    init?(answer: @escaping @MainActor (Command) -> String) {
        let file = CommandSocket.file
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        // Left over from last time. It is never removed on quit, because after an update the new app is already using it.
        unlink(file.path)
        guard let socket = CommandSocket.open(bind), chmod(file.path, 0o600) == 0, listen(socket.fileDescriptor, SOMAXCONN) == 0 else { return nil }
        source = DispatchSource.makeReadSource(fileDescriptor: socket.fileDescriptor, queue: DispatchQueue(label: "commands"))
        source.setEventHandler {
            let number = accept(socket.fileDescriptor, nil, nil)
            guard number >= 0 else { return }
            let client = FileHandle(fileDescriptor: number, closeOnDealloc: true)
            CommandSocket.limitWait(client)
            guard let data = try? client.readToEnd(), let command = Command(String(decoding: data, as: UTF8.self)) else { return }
            let reply = DispatchQueue.main.sync { MainActor.assumeIsolated { answer(command) } }
            try? client.write(contentsOf: Data(reply.utf8))
        }
        source.resume()
    }

    deinit { source.cancel() }
}
