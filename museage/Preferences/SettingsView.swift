import SwiftUI

struct SettingsView: View {
    @Environment(UsageStore.self) private var store

    @State private var tokenDraft = ""
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                SecureField("Personal API key", text: $tokenDraft)

                HStack {
                    Button("Save") { saveKey() }
                        .disabled(tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Spacer()

                    Button("Clear", role: .destructive) { clearKey() }
                }

                if let message {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("OpenCode Go")
            } footer: {
                Text("Create a personal API key in the OpenCode Console. It is stored in your Keychain.")
                    .font(.caption)
            }

            Section("Status") {
                LabeledContent("Key", value: store.hasKey ? "Saved" : "Missing")
                LabeledContent("Last update") {
                    if let date = store.lastUpdated {
                        Text(date, format: .relative(presentation: .named))
                    } else {
                        Text("Never")
                    }
                }
                if let error = store.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .onAppear {
            tokenDraft = CredentialsStore.readToken() ?? ""
        }
    }

    private func saveKey() {
        let token = tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try CredentialsStore.saveToken(token)
            message = "Saved. Refreshing…"
            Task { await store.refresh() }
        } catch {
            message = error.localizedDescription
        }
    }

    private func clearKey() {
        CredentialsStore.deleteToken()
        tokenDraft = ""
        message = "Key removed."
        Task { await store.refresh() }
    }
}
