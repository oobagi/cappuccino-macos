import Foundation

@main
enum LidTest {
    final class Fake {
        var power = true, disabled = false, shut = false, marked = false, refuses = false, sleeps = 0, charge: Int? = 80
        lazy var lid = LidGuard(.init(
            onPower: { self.power }, charge: { self.charge }, sleepDisabled: { self.disabled },
            setSleepDisabled: { if self.refuses { return false }; self.disabled = $0; return true },
            lidWantsSleep: { self.shut }, sleepNow: { self.sleeps += 1 },
            marked: { self.marked }, setMarked: { self.marked = $0; return true }))
    }

    static func check(_ passed: Bool, _ what: String) {
        guard passed else { print("FAILED: \(what)"); exit(1) }
    }

    static func main() {
        let app = NSObject(), second = NSObject()
        let a = ObjectIdentifier(app), b = ObjectIdentifier(second)

        var mac = Fake()
        mac.lid.hold(true, for: a)
        check(mac.disabled && mac.lid.isHolding, "holds on power")
        mac.lid.hold(false, for: a)
        check(!mac.disabled && mac.lid.isIdle && mac.sleeps == 0, "lets go, and an open Mac stays awake")

        mac = Fake()
        mac.lid.hold(true, for: a)
        mac.shut = true
        mac.power = false
        mac.lid.update()
        check(!mac.disabled && mac.sleeps == 1, "unplugging a shut Mac puts it to sleep")
        mac.lid.update()
        check(mac.sleeps == 1, "only once")
        mac.power = true
        mac.lid.update()
        check(mac.disabled, "holds again once plugged in")

        mac = Fake()
        mac.power = false
        mac.lid.hold(true, for: a)
        check(!mac.disabled && !mac.marked, "never holds on battery")

        mac = Fake()
        mac.power = false
        mac.lid.hold(true, for: a)
        mac.lid.allowBattery(true, for: a)
        check(mac.disabled, "holds on battery when allowed")
        mac.shut = true
        mac.charge = 21
        mac.lid.update()
        check(mac.disabled && mac.sleeps == 0, "keeps holding above the floor")
        mac.charge = 20
        mac.lid.update()
        check(!mac.disabled && mac.sleeps == 1, "a low battery puts a shut Mac to sleep")
        mac.power = true
        mac.lid.update()
        check(mac.disabled, "holds on power at any charge")

        mac = Fake()
        mac.power = false
        mac.lid.hold(true, for: a)
        mac.lid.allowBattery(true, for: a)
        mac.shut = true
        mac.lid.allowBattery(false, for: a)
        check(!mac.disabled && mac.sleeps == 1, "stops when battery is no longer allowed")

        mac = Fake()
        mac.power = false
        mac.charge = nil
        mac.lid.hold(true, for: a)
        mac.lid.allowBattery(true, for: a)
        check(!mac.disabled, "never holds on battery when the charge is unknown")

        mac = Fake()
        mac.power = false
        mac.lid.allowBattery(true, for: a)
        check(!mac.disabled, "allowing battery alone doesn't hold")
        mac.lid.hold(true, for: b)
        check(!mac.disabled, "one client's choice doesn't count for another")
        mac.lid.hold(true, for: a)
        mac.lid.hold(false, for: a)
        check(!mac.disabled, "quitting ends it on battery")

        mac = Fake()
        mac.lid.hold(true, for: a)
        mac.lid.hold(true, for: b)
        mac.lid.hold(false, for: a)
        check(mac.disabled, "an update's new copy keeps holding when the old one quits")

        mac = Fake()
        mac.marked = true
        mac.disabled = true
        mac.lid.update()
        check(!mac.disabled && !mac.marked, "puts things back after a crash or restart")

        mac = Fake()
        mac.disabled = true
        mac.lid.hold(true, for: a)
        mac.lid.hold(false, for: a)
        check(mac.disabled && !mac.marked, "leaves a setting someone else made alone")

        mac = Fake()
        mac.refuses = true
        mac.lid.hold(true, for: a)
        check(!mac.marked && !mac.lid.isHolding, "says so when macOS refuses")
        print("Lid tests passed")
    }
}
