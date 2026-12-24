import AppKit
import IOKit
import IOKit.pwr_mgt
import ServiceManagement

/// Asks the background helper to ignore the lid. The helper stops by itself if the app goes away,
/// and on battery unless that is allowed.
@MainActor
final class Lid {
    static let exists = shut() != nil

    /// Nil on a Mac without a lid.
    private static func shut() -> Bool? {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, nil, 0)?.takeRetainedValue() as? Bool
    }

    private(set) var isShut = Lid.shut() ?? false
    /// Runs when the lid opens or shuts.
    var onMove: () -> Void = {}
    private var port: IONotificationPortRef?
    private var notifier: io_object_t = 0

    private let service = SMAppService.daemon(plistName: "\(lidServiceName).plist")
    private var connection: NSXPCConnection?
    private var onBattery = false

    init() {
        guard Self.exists, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        self.port = port
        IONotificationPortSetDispatchQueue(port, .main)
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { IOObjectRelease(root) }
        // Lives as long as the app, so it never needs to stop.
        IOServiceAddInterestNotification(port, root, kIOGeneralInterest, { context, _, message, _ in
            // kIOPMMessageClamshellStateChange, which Swift can't import.
            guard message == 0xE003_4100, let context else { return }
            let lid = Unmanaged<Lid>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { lid.moved() }
        }, Unmanaged.passUnretained(self).toOpaque(), &notifier)
    }

    private func moved() {
        let shut = Self.shut() ?? false
        guard shut != isShut else { return }
        isShut = shut
        onMove()
        // macOS leaves the built-in screen lit when the lid isn't allowed to put it to sleep.
        if shut, connection != nil, !hasOtherScreen {
            _ = try? Process.run(URL(fileURLWithPath: "/usr/bin/pmset"), arguments: ["displaysleepnow"])
        }
    }

    var hasOtherScreen: Bool {
        var screens = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(16, &screens, &count) == .success else { return false }
        return screens.prefix(Int(count)).contains { CGDisplayIsBuiltin($0) == 0 }
    }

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

    func hold(_ on: Bool, onBattery: Bool) {
        let changed = onBattery != self.onBattery
        self.onBattery = onBattery
        guard on else {
            // The helper lets go as soon as the connection ends.
            connection?.invalidate()
            connection = nil
            return
        }
        if changed, let connection { return askBattery(connection) }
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
        if onBattery { askBattery(connection) }
    }

    private func askBattery(_ connection: NSXPCConnection) {
        let proxy = connection.remoteObjectProxyWithErrorHandler { [weak self, weak connection] _ in
            // Right after an update, the old helper may still be running and not know this. It leaves 10 seconds after the connection ends.
            DispatchQueue.main.async {
                guard let self, let connection, self.connection === connection else { return }
                self.connection = nil
                connection.invalidate()
                DispatchQueue.main.asyncAfter(deadline: .now() + 12) { self.onMove() }
            }
        }
        (proxy as? LidService)?.allowBattery(onBattery) { _ in }
    }
}
