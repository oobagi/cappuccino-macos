import Foundation

/// What the app may ask its background helper to do. Both are built from this file.
@objc protocol LidService {
    /// Replies with whether closing the lid is now ignored.
    func hold(_ on: Bool, reply: @escaping (Bool) -> Void)
    /// Also ignore the lid on battery, until the charge gets low.
    func allowBattery(_ on: Bool, reply: @escaping (Bool) -> Void)
}

let lidServiceName = "io.github.oobagi.cappuccino.lid"
