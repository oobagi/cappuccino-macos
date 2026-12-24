import SwiftUI

/// The setting for closing the lid without going to sleep.
struct LidToggle: View {
    @ObservedObject var caffeine: Caffeine
    @AppStorage(CaffeineKey.lidClosed) private var lidClosed = false
    @State private var needsApproval = false
    @State private var problem: String?

    var body: some View {
        Toggle(isOn: Binding(get: { lidClosed }, set: set)) {
            Text("Keep working with the lid closed")
            Text(problem ?? "Only while plugged in. When off, closing the lid puts your Mac to sleep.")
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
