import SwiftUI

struct SettingsView: View {
    @Environment(RobotConnection.self) private var robot
    @Environment(\.dismiss) private var dismiss
    @AppStorage(RobotConnection.addressKey) private var saved = ""
    @State private var typed = ""

    private var valid: Bool {
        typed.trimmingCharacters(in: .whitespaces).isEmpty || RobotAddress(typed) != nil
    }

    var body: some View {
        Form {
            Section {
                TextField("Robot address", text: $typed, prompt: Text("Automatic"))
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    #endif
                    .onSubmit(apply)
                LabeledContent("Connection", value: connection)
                Button("Connect", action: apply).disabled(!valid)
            } footer: {
                Text("Leave it empty to find QBi on this Wi-Fi. Otherwise type a name or address, like QBi-2.local or 192.168.1.20.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        .onAppear { typed = saved }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        #endif
    }

    private var connection: String {
        guard robot.link == .connected, let address = robot.address else { return "Searching…" }
        return address.host
    }

    private func apply() {
        guard valid else { return }
        saved = typed.trimmingCharacters(in: .whitespaces)
        robot.reconnect()
    }
}
