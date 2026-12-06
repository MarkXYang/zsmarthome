import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var vm: GarageViewModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var discovery = LanDiscovery()

    @State private var hostInput: String = ""
    @State private var tokenInput: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Device Connection") {
                    TextField("Host or IP (e.g. 10.0.0.15 or garage-9a97.local)", text: $hostInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)

                    SecureField("Auth Token (optional)", text: $tokenInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("LAN Discovery (Bonjour / mDNS)") {
                    Button {
                        if discovery.isSearching {
                            discovery.stop()
                        } else {
                            discovery.start()
                        }
                    } label: {
                        HStack {
                            Image(systemName: "bonjour")
                            Text(discovery.isSearching ? "Stop Scanning" : "Discover Garage Doors on LAN")
                            Spacer()
                            if discovery.isSearching {
                                ProgressView()
                            }
                        }
                    }

                    ForEach(discovery.devices) { dev in
                        Button {
                            hostInput = dev.host
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(dev.name)
                                        .font(.body)
                                        .foregroundStyle(.primary)
                                    Text(dev.host)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if EndpointBuilder.cleanHost(hostInput) == dev.host {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        discovery.stop()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        discovery.stop()
                        vm.saveSettings(newHost: hostInput, newToken: tokenInput)
                        dismiss()
                    }
                }
            }
            .onAppear {
                hostInput = vm.host
                tokenInput = vm.token
            }
            .onDisappear {
                discovery.stop()
            }
        }
    }
}
