import SwiftUI

/// The panel's switch for closing the lid without going to sleep.
struct LidToggle: View {
    @ObservedObject var caffeine: Caffeine
    @AppStorage(CaffeineKey.lidClosed) private var lidClosed = false
    @State private var needsApproval = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(get: { lidClosed }, set: set)) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Stay awake with the lid closed").font(.label)
                    Text(problem ?? "Only while plugged in").font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch).controlSize(.mini)
            if lidClosed, needsApproval {
                Button("Allow in System Settings…") { caffeine.lid.openApproval() }.controlSize(.small)
            }
        }
        // Notices when it gets allowed in System Settings.
        .task(id: lidClosed) {
            while lidClosed, !Task.isCancelled {
                needsApproval = caffeine.lid.needsApproval
                guard needsApproval else { return caffeine.tick() }
                try? await Task.sleep(for: .seconds(2))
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
