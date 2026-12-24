import SwiftUI
import UniformTypeIdentifiers

struct CupOptions: View {
    @ObservedObject var caffeine: Caffeine
    @AppStorage(CaffeineKey.times) private var times = CaffeineKey.defaultTimes
    @AppStorage(CaffeineKey.quickTime) private var quickTime = -1.0
    @AppStorage(CaffeineKey.menuTime) private var menuTime = "short"
    @AppStorage(CaffeineKey.displayOn) private var displayOn = true
    @AppStorage(CaffeineKey.batteryFloor) private var batteryFloor = 0
    @AppStorage(CaffeineKey.startsOnLaunch) private var startsOnLaunch = false
    @AppStorage(CaffeineKey.notifies) private var notifies = false
    @State private var apps = UserDefaults.standard.stringArray(forKey: CaffeineKey.apps) ?? []
    @State private var draft = ""

    var body: some View {
        Section {
            Picker("Time left in the menu bar", selection: $menuTime) {
                Text("Short").tag("short")
                Text("To the Second").tag("exact")
                Text("Off").tag("off")
            }
            TextField("Times", text: $draft, prompt: Text(CaffeineKey.defaultTimes))
                .onAppear { draft = times }
                .onSubmit(save).onDisappear(perform: save)
            Picker("Start button", selection: $quickTime) {
                Text("Last Time Used").tag(-1.0)
                ForEach(caffeine.times, id: \.self) { Text(shortTime($0)).tag($0) }
                Text("Until You Stop It").tag(0.0)
            }
        }
        Section("While Cappuccino is on") {
            Toggle(isOn: $displayOn) {
                Text("Keep the screen on")
                Text("When off, the screen can go dark while your Mac keeps working.")
            }
            if Lid.exists { LidToggle(caffeine: caffeine) }
        }
        Section {
            Toggle("Start when Cappuccino opens", isOn: $startsOnLaunch)
            Toggle("Notify me when time runs out", isOn: $notifies)
            Picker("Stop when the battery reaches", selection: $batteryFloor) {
                Text("Never").tag(0)
                ForEach([5, 10, 20, 30, 50], id: \.self) { Text("\($0)%").tag($0) }
            }
        }
        .onChange(of: [displayOn ? 1 : 0, batteryFloor]) { caffeine.tick() }
        .onChange(of: menuTime) { caffeine.tick() }
        Section {
            ForEach(apps, id: \.self) { id in
                let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
                HStack {
                    if let url { Image(nsImage: NSWorkspace.shared.icon(forFile: url.path).thumbnail).resizable().frame(width: 20, height: 20) }
                    Text(url?.deletingPathExtension().lastPathComponent ?? id)
                    Spacer()
                    Button { set(apps.filter { $0 != id }) } label: { Image(systemName: "minus.circle.fill") }
                        .buttonStyle(.plain).foregroundStyle(.secondary).help("Remove").accessibilityLabel("Remove")
                }
            }
            Button("Add App…", action: add)
        } header: {
            Text("Stay awake while these apps are open")
        }
    }

    /// Keeps the times it can read and drops the rest.
    private func save() {
        let read = parseTimes(draft)
        times = read.isEmpty ? CaffeineKey.defaultTimes : read.map(shortTime).joined(separator: ", ")
        draft = times
        if quickTime > 0, !caffeine.times.contains(quickTime) { quickTime = -1 }
    }

    private func add() {
        let picker = NSOpenPanel()
        picker.directoryURL = URL(fileURLWithPath: "/Applications")
        picker.allowedContentTypes = [.application]
        picker.allowsMultipleSelection = true
        guard picker.runModal() == .OK else { return }
        let picked = picker.urls.compactMap { Bundle(url: $0)?.bundleIdentifier }
        set(apps + picked.filter { !apps.contains($0) })
    }

    private func set(_ next: [String]) {
        apps = next
        UserDefaults.standard.set(next, forKey: CaffeineKey.apps)
        caffeine.tick()
    }
}
