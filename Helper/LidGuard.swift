import Foundation

/// Decides when closing the lid may be ignored: only while the app asks for it, and on battery only if it asks for that too.
final class LidGuard {
    /// On battery, it lets go at this charge.
    static let floor = 20

    /// Everything it reads or changes on the Mac, so tests can stand in for it.
    struct Mac {
        var onPower: () -> Bool
        /// The battery's percentage, or nil if it can't be read.
        var charge: () -> Int?
        /// Whether macOS is ignoring every kind of sleep right now.
        var sleepDisabled: () -> Bool
        /// Returns false if macOS refused.
        var setSleepDisabled: (Bool) -> Bool
        /// Whether the lid is shut and would normally put the Mac to sleep.
        var lidWantsSleep: () -> Bool
        var sleepNow: () -> Void
        /// A note on disk that this helper made the change, because macOS keeps it even after a restart.
        var marked: () -> Bool
        var setMarked: (Bool) -> Bool
    }

    private let mac: Mac
    private var clients: Set<ObjectIdentifier> = []
    private var batteryClients: Set<ObjectIdentifier> = []

    init(_ mac: Mac) { self.mac = mac }

    var isWanted: Bool { !clients.isEmpty }
    var isIdle: Bool { !isWanted && !mac.marked() }
    var isHolding: Bool { mac.marked() && mac.sleepDisabled() }

    func hold(_ on: Bool, for client: ObjectIdentifier) {
        if on { clients.insert(client) } else {
            clients.remove(client)
            batteryClients.remove(client)
        }
        update()
    }

    func allowBattery(_ on: Bool, for client: ObjectIdentifier) {
        if on { batteryClients.insert(client) } else { batteryClients.remove(client) }
        update()
    }

    private var hasPower: Bool {
        mac.onPower() || !batteryClients.isDisjoint(with: clients) && mac.charge() ?? 0 > Self.floor
    }

    func update() {
        if !clients.isEmpty, hasPower {
            // If someone turned sleep off themselves, it isn't ours to turn back on.
            guard !mac.sleepDisabled() else { return }
            // Marked first, so a crash in between still gets cleaned up.
            guard mac.setMarked(true) else { return }
            if !mac.setSleepDisabled(true) { _ = mac.setMarked(false) }
        } else if mac.marked() {
            guard mac.setSleepDisabled(false) else { return }
            _ = mac.setMarked(false)
            // macOS only acts at the moment the lid shuts, so a lid that is already shut needs a push.
            if mac.lidWantsSleep() { mac.sleepNow() }
        }
    }
}
