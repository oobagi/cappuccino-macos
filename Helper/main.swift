// Runs as root, because macOS lets nothing else ignore the lid. launchd starts it when the app connects,
// and again after a restart or crash, so that it can put things back.
import Foundation
import IOKit
import IOKit.ps
import Security

let mark = "/var/db/\(lidServiceName)"

func pmset(_ arguments: String...) -> Bool {
    guard let task = try? Process.run(URL(fileURLWithPath: "/usr/bin/pmset"), arguments: arguments) else { return false }
    task.waitUntilExit()
    return task.terminationStatus == 0
}

func powerFlag(_ key: String) -> Bool {
    let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
    defer { IOObjectRelease(root) }
    return IORegistryEntryCreateCFProperty(root, key as CFString, nil, 0)?.takeRetainedValue() as? Bool ?? false
}

/// Waits for macOS to take the change in, because it ignores a request to sleep until then.
func setSleepDisabled(_ on: Bool) -> Bool {
    guard pmset("-a", "disablesleep", on ? "1" : "0") else { return false }
    for _ in 0..<40 where powerFlag("SleepDisabled") != on { usleep(50_000) }
    return powerFlag("SleepDisabled") == on
}

let lid = LidGuard(.init(
    onPower: {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return false }
        return IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? == kIOPMACPowerKey
    },
    charge: {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any]
            if details?[kIOPSTypeKey] as? String == kIOPSInternalBatteryType { return details?[kIOPSCurrentCapacityKey] as? Int }
        }
        return nil
    },
    sleepDisabled: { powerFlag("SleepDisabled") },
    setSleepDisabled: setSleepDisabled,
    lidWantsSleep: { powerFlag("AppleClamshellState") && powerFlag("AppleClamshellCausesSleep") },
    sleepNow: { _ = pmset("sleepnow") },
    marked: { FileManager.default.fileExists(atPath: mark) },
    setMarked: { on in
        if on { return FileManager.default.createFile(atPath: mark, contents: nil) }
        return (try? FileManager.default.removeItem(atPath: mark)) != nil
    }))

/// Leaves once there is nothing to look after. launchd starts it again when needed.
func leaveSoon() {
    DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
        if lid.isIdle { exit(0) }
        // Something went wrong putting things back, so try again.
        if !lid.isWanted { lid.update(); leaveSoon() }
    }
}

final class Client: NSObject, LidService {
    func hold(_ on: Bool, reply: @escaping (Bool) -> Void) {
        DispatchQueue.main.async {
            lid.hold(on, for: ObjectIdentifier(self))
            reply(lid.isHolding)
        }
    }

    func allowBattery(_ on: Bool, reply: @escaping (Bool) -> Void) {
        DispatchQueue.main.async {
            lid.allowBattery(on, for: ObjectIdentifier(self))
            reply(lid.isHolding)
        }
    }
}

final class Door: NSObject, NSXPCListenerDelegate {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        let client = Client()
        connection.exportedInterface = NSXPCInterface(with: LidService.self)
        connection.exportedObject = client
        // Also runs when the app quits or crashes.
        connection.invalidationHandler = {
            DispatchQueue.main.async {
                lid.hold(false, for: ObjectIdentifier(client))
                leaveSoon()
            }
        }
        connection.resume()
        return true
    }
}

/// The team that signed this helper, or nil for a build without a certificate.
func ownTeam() -> String? {
    var code: SecCode?
    var file: SecStaticCode?
    var info: CFDictionary?
    guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
          SecCodeCopyStaticCode(code, [], &file) == errSecSuccess, let file,
          SecCodeCopySigningInformation(file, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess
    else { return nil }
    return (info as? [CFString: Any])?[kSecCodeInfoTeamIdentifier] as? String
}

signal(SIGTERM, SIG_IGN)
let terminated = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
terminated.setEventHandler {
    if FileManager.default.fileExists(atPath: mark), setSleepDisabled(false) { try? FileManager.default.removeItem(atPath: mark) }
    exit(0)
}
terminated.resume()

let door = Door()
let listener = NSXPCListener(machServiceName: lidServiceName)
if let team = ownTeam() {
    // Only Cappuccino itself, signed by the same team, may connect.
    listener.setConnectionCodeSigningRequirement(
        "anchor apple generic and identifier \"io.github.oobagi.cappuccino\" and certificate leaf[subject.OU] = \"\(team)\"")
    listener.delegate = door
    listener.resume()
}

// Runs when the charger or the charge changes.
if let source = IOPSNotificationCreateRunLoopSource({ _ in lid.update() }, nil)?.takeRetainedValue() {
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
}
// After a crash, gives the app a moment to reconnect before putting things back.
DispatchQueue.main.asyncAfter(deadline: .now() + 5) { lid.update(); leaveSoon() }
RunLoop.main.run()
