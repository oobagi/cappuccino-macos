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
                Text("Stops at 20%. Your Mac can get hot, so don’t put it in a bag.")
            }
            .onChange(of: onBattery) { caffeine.tick() }
            .alert("Your Mac won’t sleep in a bag", isPresented: $warns) {
                Button("Turn On") { onBattery = true }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("While a cup is running, closing the lid won’t put your Mac to sleep, even on battery. In a bag it can get hot and drain to 20%. Stop the cup before you pack it.")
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
