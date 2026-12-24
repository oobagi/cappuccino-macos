import SwiftUI

@main
@MainActor
final class Cappuccino: Shell {
    private let caffeine = Caffeine()

    static func main() {
        let cappuccino = Cappuccino()
        run(cappuccino)
    }

    override var content: AnyView { AnyView(CupView(caffeine: caffeine, updater: updater)) }
    override var options: AnyView { AnyView(CupOptions(caffeine: caffeine)) }
    override var optionsSymbol: String { "cup.and.saucer" }
    override var quickActionName: String { "Starts or stops" }
    override func quickAction() { caffeine.toggle() }
    override func willOpen() { caffeine.watching = true }
    override func didClose() { caffeine.watching = false }
    override func start() { caffeine.onChange = { [weak self] in self?.updateItem() } }

    override func updateItem() {
        guard let button = item.button else { return }
        let icon = Mark.menuIcon(level: caffeine.level)
        button.image = updater.release == nil ? icon : Look.badged(icon)
        button.title = switch (UserDefaults.standard.string(forKey: CaffeineKey.menuTime) ?? "short", caffeine.remaining) {
        case ("off", _), (_, nil): ""
        case ("exact", let time?): exactTime(time)
        // Rounded to hours, because macOS hides items that don't fit beside the notch.
        case (_, let time?): time > 5400 ? "\(Int((time / 3600).rounded()))h" : shortTime(time)
        }
    }
}

struct CupView: View {
    @ObservedObject var caffeine: Caffeine
    @ObservedObject var updater: Updater
    @AppStorage(CaffeineKey.displayOn) private var displayOn = true
    @AppStorage(CaffeineKey.times) private var timesText = CaffeineKey.defaultTimes
    /// The time being poured, while dragging. Infinity means until stopped.
    @State private var pouring: TimeInterval?

    var body: some View {
        VStack(spacing: 14) {
            header
            UpdateRow(updater: updater)
            PourBar(times: caffeine.times, level: level, pouring: $pouring) { caffeine.start($0 == .infinity ? nil : $0) }
            // Without a lid, the display is the next most useful switch. It is always in Settings.
            if Lid.exists {
                LidToggle(caffeine: caffeine)
            } else {
                Toggle(isOn: Binding(get: { displayOn }, set: { displayOn = $0; caffeine.tick() })) {
                    Text("Keep the display on").font(.label).frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch).controlSize(.mini)
            }
        }
        .padding(16).frame(width: 312)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Cup(level: level, active: pouring != nil || caffeine.isAwake).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.label).foregroundStyle(.secondary).lineLimit(1)
                Text(title).font(.hero).contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            HStack {
                Button(action: caffeine.toggle) {
                    Image(systemName: caffeine.session == nil ? "play.fill" : "stop.fill").font(.system(size: 15))
                        .frame(width: 28, height: 28).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help(caffeine.session == nil ? "Start" : "Stop").accessibilityLabel(caffeine.session == nil ? "Start" : "Stop")
                OptionsButton()
            }
        }
    }

    private var level: Double { pouring.map { Pour.level($0, times: caffeine.times) } ?? caffeine.level ?? 0 }

    private var label: String {
        if let pouring { return pouring == .infinity ? "Until you stop it" : "Until " + clock(Date().addingTimeInterval(pouring)) }
        if case .until(let end) = caffeine.session { return "Until " + clock(end) }
        if caffeine.session == .forever { return "Until you stop it" }
        if let app = caffeine.app { return "While \(app) is open" }
        return caffeine.batteryLow ? "Battery low" : "Your Mac can sleep"
    }

    private var title: String {
        if let pouring { return pouring == .infinity ? "Awake" : shortTime(pouring) }
        if let time = caffeine.remaining { return time < 600 ? exactTime(time) : shortTime(time) }
        return caffeine.isAwake ? "Awake" : "Off"
    }

    private func clock(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
}
