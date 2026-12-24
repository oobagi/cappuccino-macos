import SwiftUI

/// The setting for closing the lid without going to sleep.
struct LidToggle: View {
    @ObservedObject var caffeine: Caffeine
    @AppStorage(CaffeineKey.lidClosed) private var lidClosed = false
    @AppStorage(CaffeineKey.lidOnBattery) private var onBattery = false
    @State private var warns = false
    @State private var needsApproval = false
    @State private var problem: String?

    var body: some View {
        Toggle(isOn: Binding(get: { lidClosed }, set: set)) {
            Text("Keep working with the lid closed")
            Text(problem ?? "\(lidClosed && onBattery ? "" : "Only while plugged in. ")When off, closing the lid puts your Mac to sleep.")
        }
        // Notices when it gets allowed in System Settings.
        .task(id: lidClosed) {
            while lidClosed, !Task.isCancelled {
                needsApproval = caffeine.lid.needsApproval
                guard needsApproval else { return caffeine.tick() }
                try? await Task.sleep(for: .seconds(2))
            }
        }
        if lidClosed, needsApproval {
            LabeledContent("Allow Cappuccino in System Settings to finish") {
                Button("Open…") { caffeine.lid.openApproval() }
            }
        }
        if lidClosed {
            Toggle(isOn: Binding(get: { onBattery }, set: { if $0 { warns = true } else { onBattery = false } })) {
                Text("On battery too")
                Text("Until the battery reaches 20%. Turn Cappuccino off before you pack your Mac away.")
            }
            .onChange(of: onBattery) { caffeine.tick() }
            .alert("Keep running on battery with the lid closed?", isPresented: $warns) {
                Button("Turn On") { onBattery = true }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your Mac will stay on when you close it, even when it’s unplugged. Turn Cappuccino off before you put your Mac in a backpack or case, or it could overheat.")
            }
        }
    }

    private func set(_ on: Bool) {
        problem = nil
        if on {
            do { try caffeine.lid.install() } catch {
                problem = "Couldn’t turn this on. \(error.localizedDescription)"
                return
            }
        } else {
            caffeine.lid.remove()
        }
        lidClosed = on
        caffeine.tick()
    }
}
