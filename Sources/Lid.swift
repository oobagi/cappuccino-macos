import IOKit
import ServiceManagement

/// Asks the background helper to ignore the lid. The helper stops by itself on battery, or if the app goes away.
@MainActor
final class Lid {
    static let exists: Bool = {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, nil, 0) != nil
    }()

    private let service = SMAppService.daemon(plistName: "\(lidServiceName).plist")
    private var connection: NSXPCConnection?

    var needsApproval: Bool { service.status == .requiresApproval }

    /// Installs the helper. macOS then asks an administrator to allow it in System Settings.
    func install() throws {
        guard service.status != .enabled else { return }
        do { try service.register() } catch where service.status != .requiresApproval { throw error }
        if needsApproval { openApproval() }
    }

    func openApproval() { SMAppService.openSystemSettingsLoginItems() }

    /// Lets the lid work again before removing the helper.
    func remove() {
        guard let old = connection else { return unregister() }
        connection = nil
        nonisolated(unsafe) let connection = old
        let done: @Sendable () -> Void = {
            DispatchQueue.main.async { connection.invalidate(); self.unregister() }
        }
        let proxy = connection.remoteObjectProxyWithErrorHandler { _ in done() } as? LidService
        proxy?.hold(false) { _ in done() }
    }

    private func unregister() { service.unregister { _ in } }

    func hold(_ on: Bool) {
        guard on else {
            // The helper lets go as soon as the connection ends.
            connection?.invalidate()
            connection = nil
            return
        }
        guard connection == nil, service.status == .enabled else { return }
        let next = NSXPCConnection(machServiceName: lidServiceName, options: .privileged)
        next.remoteObjectInterface = NSXPCInterface(with: LidService.self)
        next.interruptionHandler = { [weak self, weak next] in
            // The helper restarted, so ask again.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { if let next, self?.connection === next { self?.ask(next) } }
        }
        next.invalidationHandler = { [weak self, weak next] in
            DispatchQueue.main.async { if let next, self?.connection === next { self?.connection = nil } }
        }
        connection = next
        next.resume()
        ask(next)
    }

    private func ask(_ connection: NSXPCConnection) {
        (connection.remoteObjectProxyWithErrorHandler { _ in } as? LidService)?.hold(true) { _ in }
    }
}
