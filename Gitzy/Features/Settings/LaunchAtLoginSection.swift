import SwiftUI

/// The "Open Gitzy when I log in" switch. Reminders only come while Gitzy is running, so this keeps them working.
struct LaunchAtLoginSection: View {
    @State private var state = LaunchAtLogin.state
    @State private var problem: String?

    var body: some View {
        Section("Startup") {
            Toggle("Open Gitzy when I log in", isOn: toggleBinding)
            if state == .needsApproval {
                HStack(alignment: .firstTextBaseline) {
                    Text("macOS needs your OK. Allow Gitzy under Login Items in System Settings.")
                        .font(.system(size: 12))
                        .foregroundStyle(.orange)
                    Spacer()
                    Button("Open System Settings") { LaunchAtLogin.openLoginItemsSettings() }
                }
            }
            if let problem {
                Text(problem)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }
        }
        // The answer can change in System Settings while this window is open.
        .onAppear { state = LaunchAtLogin.state }
    }

    private var toggleBinding: Binding<Bool> {
        Binding(
            get: { state != .off },
            set: { isOn in
                do {
                    try LaunchAtLogin.set(isOn)
                    problem = nil
                } catch {
                    problem = "macOS would not change it: \(error.localizedDescription)"
                }
                state = LaunchAtLogin.state
            }
        )
    }
}
