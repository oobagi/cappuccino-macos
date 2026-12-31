import AppKit
import IOKit.ps
import IOKit.pwr_mgt
import UserNotifications

enum CaffeineKey {
    static let times = "times"
    static let quickTime = "quickTime"
    static let menuTime = "menuTime"
    static let displayOn = "keepsDisplayOn"
    static let batteryFloor = "batteryFloor"
    static let lidClosed = "awakeWithLidClosed"
    static let lidOnBattery = "awakeWithLidClosedOnBattery"
    static let apps = "awakeApps"
    static let startsOnLaunch = "startsOnLaunch"
    static let notifies = "notifiesAtEnd"
    static let lastTime = "lastTime"
    static let session = "session"
    static let defaultTimes = "15m, 30m, 1h, 2h, 3h, 4h, 8h"
}

/// Keeps the Mac awake, for a set time or while chosen apps are open.
@MainActor
final class Caffeine: ObservableObject {
    enum Session: Equatable { case until(Date), forever }

    @Published private(set) var session: Session?
    /// The open app that is keeping the Mac awake, if any.
    @Published private(set) var app: String?
    @Published private(set) var batteryLow = false
    @Published private(set) var now = Date()
    var onChange: () -> Void = {}
    /// Counts every second while the panel is open.
    var watching = false { didSet { tick() } }

    let lid = Lid()
    private let settings = UserDefaults.standard
    private var assertion: IOPMAssertionID = 0
    private var holdsDisplay = false
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []

    init() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification, NSWorkspace.didWakeNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            })
        }
        lid.onMove = { [weak self] in self?.tick() }
        // Picks up where it left off, for example after an update.
        let saved = settings.double(forKey: CaffeineKey.session)
        if saved == -1 { session = .forever } else if saved > Date().timeIntervalSince1970 { session = .until(Date(timeIntervalSince1970: saved)) }
        if session == nil, settings.bool(forKey: CaffeineKey.startsOnLaunch) { startQuick() }
        tick()
    }

    var isAwake: Bool { session != nil || app != nil }

    /// Seconds left, or nil when there is no end time.
    var remaining: TimeInterval? {
        guard case .until(let end) = session else { return nil }
        return max(0, end.timeIntervalSince(now))
    }

    var level: Double? { isAwake ? Pour.level(remaining ?? .infinity, times: times) : nil }

    var times: [TimeInterval] {
        let chosen = parseTimes(settings.string(forKey: CaffeineKey.times) ?? CaffeineKey.defaultTimes)
        return chosen.isEmpty ? parseTimes(CaffeineKey.defaultTimes) : chosen
    }

    /// Nil means forever.
    func start(_ seconds: TimeInterval?) {
        settings.set(seconds ?? 0, forKey: CaffeineKey.lastTime)
        set(seconds.map { .until(Date().addingTimeInterval($0)) } ?? .forever)
    }

    /// Starts the time picked in Settings, or the last one used.
    func startQuick() {
        let picked = settings.object(forKey: CaffeineKey.quickTime) as? Double ?? -1
        let seconds = picked >= 0 ? picked : settings.object(forKey: CaffeineKey.lastTime) as? Double ?? 3600
        start(seconds == 0 ? nil : seconds)
    }

    func stop() { set(nil) }
    func toggle() { session == nil ? startQuick() : stop() }

    /// What the panel and the terminal say beside the cup.
    var label: String {
        if case .until(let end) = session { return "Until " + clock(end) }
        if session == .forever { return "Until you stop it" }
        if let app { return "While \(app) is open" }
        return batteryLow ? "Battery low" : Reply.off.label
    }

    var title: String {
        if let remaining { return remaining < 600 ? exactTime(remaining) : shortTime(remaining) }
        return isAwake ? "Awake" : Reply.off.title
    }

    /// Runs a command from a terminal.
    func run(_ command: Command) -> Reply {
        switch command {
        case .status: tick()
        case .off: stop()
        case .start(let seconds):
            start(seconds)
            if session == nil { return Reply(worked: false, message: "The battery is too low, so your Mac can sleep.") }
        }
        let color = Look.color.usingColorSpace(.sRGB) ?? Mark.color
        return Reply(message: message, label: label, title: title, level: level,
                     color: [color.redComponent, color.greenComponent, color.blueComponent].map { Int(($0 * 255).rounded()) })
    }

    private var message: String {
        if case .until(let end) = session, let remaining { return "Awake until \(clock(end)), \(shortTime(remaining)) left." }
        if session == .forever { return "Awake until you turn it off." }
        return app.map { "Awake while \($0) is open." } ?? Reply.off.message
    }

    private func set(_ next: Session?) {
        session = next
        switch next {
        case .until(let end): settings.set(end.timeIntervalSince1970, forKey: CaffeineKey.session)
        case .forever: settings.set(-1.0, forKey: CaffeineKey.session)
        case nil: settings.removeObject(forKey: CaffeineKey.session)
        }
        if next != nil, settings.bool(forKey: CaffeineKey.notifies) {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
        tick()
    }

    /// Checks everything that can start or stop it, then plans the next check.
    func tick() {
        now = Date()
        timer?.invalidate()
        let floor = settings.integer(forKey: CaffeineKey.batteryFloor)
        batteryLow = floor > 0 && (batteryPercent().map { $0 <= floor } ?? false)
        if case .until(let end) = session, end <= now { return finish("Your Mac can sleep again.") }
        if batteryLow, session != nil { return finish("The battery is at \(floor)% or less, so your Mac can sleep again.") }

        let chosen = Set(settings.stringArray(forKey: CaffeineKey.apps) ?? [])
        let open = chosen.isEmpty || batteryLow ? nil : NSWorkspace.shared.runningApplications.first { chosen.contains($0.bundleIdentifier ?? "") }
        if app != open?.localizedName { app = open?.localizedName }
        hold()
        onChange()

        guard let wait = nextTick(checksBattery: floor > 0) else { return }
        let next = Timer(timeInterval: wait, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        next.tolerance = wait > 1 ? 1 : 0.05
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    /// Seconds until something can change, or nil if nothing will by itself.
    private func nextTick(checksBattery: Bool) -> TimeInterval? {
        guard isAwake else { return nil }
        guard let remaining else { return checksBattery ? 60 : nil }
        let everySecond = watching || remaining <= 60 || settings.string(forKey: CaffeineKey.menuTime) == "exact"
        // The time left is shown in whole minutes, so wake just as the next one starts.
        let toNextMinute = remaining.truncatingRemainder(dividingBy: 60)
        return min(everySecond ? 1 : toNextMinute < 1 ? toNextMinute + 60 : toNextMinute, max(0.05, remaining))
    }

    private func finish(_ reason: String) {
        if settings.bool(forKey: CaffeineKey.notifies) {
            let content = UNMutableNotificationContent()
            content.title = "Cappuccino finished"
            content.body = reason
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "end", content: content, trigger: nil))
        }
        set(nil)
    }

    /// Asks macOS to stay awake, or lets it go. macOS also lets go by itself if the app quits.
    private func hold() {
        lid.hold(isAwake && settings.bool(forKey: CaffeineKey.lidClosed), onBattery: settings.bool(forKey: CaffeineKey.lidOnBattery))
        // With the lid shut there is no screen to keep on, unless another one is connected.
        let display = (settings.object(forKey: CaffeineKey.displayOn) as? Bool ?? true) && !(lid.isShut && !lid.hasOtherScreen)
        if assertion != 0, !isAwake || display != holdsDisplay {
            IOPMAssertionRelease(assertion)
            assertion = 0
        }
        guard isAwake, assertion == 0 else { return }
        holdsDisplay = display
        let type = display ? kIOPMAssertionTypePreventUserIdleDisplaySleep : kIOPMAssertionTypePreventUserIdleSystemSleep
        IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Cappuccino" as CFString, &assertion)
    }

    /// Nil on power, or on a Mac without a battery.
    private func batteryPercent() -> Int? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? == kIOPMBatteryPowerKey,
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any]
            if let charge = details?[kIOPSCurrentCapacityKey] as? Int { return charge }
        }
        return nil
    }
}

func clock(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
