import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var vm: GarageViewModel
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    connectionHeader
                    doorStatusCard
                    actionButtons
                    if let err = vm.errorMessage {
                        banner(text: err, color: .red)
                    } else if let msg = vm.statusMessage {
                        banner(text: msg, color: .blue)
                    }
                    if let tel = vm.telemetry {
                        telemetryCard(tel)
                    }
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.08, blue: 0.12).ignoresSafeArea())
            .navigationTitle("zSmartHome")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        Task { await vm.refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(vm)
            }
            .alert("Close Garage Door?", isPresented: $vm.showCloseConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Close", role: .destructive) {
                    vm.confirmClose()
                }
            } message: {
                Text("Make sure the garage door path is clear before closing.")
            }
            .onAppear {
                vm.onAppear()
            }
            .onDisappear {
                vm.onDisappear()
            }
        }
    }

    private var connectionHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Garage Door")
                    .font(.headline)
                Text(vm.host)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(vm.wsConnected ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)
                Text(vm.wsConnected ? "Live WS" : "HTTP Poll")
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.08), in: Capsule())
        }
    }

    private var doorStatusCard: some View {
        VStack(spacing: 12) {
            Image(systemName: iconForState(vm.door.state))
                .font(.system(size: 56, weight: .medium))
                .foregroundStyle(colorForState(vm.door.state))
                .opacity(vm.door.state.isTransit ? 0.7 : 1.0)
                .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: vm.door.state.isTransit)

            Text(vm.door.state.displayTitle)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(colorForState(vm.door.state))

            Text("Source: \(vm.door.source.rawValue)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .background(Color(red: 0.11, green: 0.14, blue: 0.20), in: RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(colorForState(vm.door.state).opacity(0.35), lineWidth: 1)
        )
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button {
                vm.requestPrimaryAction()
            } label: {
                HStack {
                    if vm.isBusy {
                        ProgressView()
                            .tint(.white)
                    }
                    Text(vm.door.state.primaryLabel)
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
            .buttonStyle(.borderedProminent)
            .tint(vm.door.state == .open ? .orange : .blue)
            .disabled(vm.isBusy)

            Button {
                vm.sendCommand("toggle")
            } label: {
                Text("Pulse Relay (Toggle)")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.bordered)
            .disabled(vm.isBusy)
        }
    }

    private func banner(text: String, color: Color) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
    }

    private func telemetryCard(_ tel: DeviceTelemetry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Device Telemetry")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack {
                metric("IP", tel.ip.isEmpty ? vm.host : tel.ip)
                Spacer()
                metric("Uptime", formatUptime(tel.uptimeMs))
                Spacer()
                metric("Heap", "\(tel.heapFree) B")
            }
            HStack {
                metric("Host", tel.hostname.isEmpty ? "-" : "\(tel.hostname).local")
                Spacer()
                metric("HTTP", "\(tel.httpReqs)")
                Spacer()
                metric("Stack", tel.stackOk ? "OK" : "WARN")
            }
        }
        .padding(14)
        .background(Color(red: 0.11, green: 0.14, blue: 0.20), in: RoundedRectangle(cornerRadius: 16))
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.monospaced())
        }
    }

    private func iconForState(_ state: DoorState) -> String {
        switch state {
        case .closed: return "door.garage.closed"
        case .open: return "door.garage.open"
        case .opening, .closing: return "arrow.up.arrow.down.circle"
        case .fault: return "exclamationmark.triangle.fill"
        case .unknown: return "questionmark.circle"
        }
    }

    private func colorForState(_ state: DoorState) -> Color {
        switch state {
        case .closed: return .green
        case .open: return .orange
        case .opening, .closing: return .blue
        case .fault: return .red
        case .unknown: return .gray
        }
    }

    private func formatUptime(_ ms: Int64) -> String {
        let secs = max(0, ms / 1000)
        let h = secs / 3600
        let m = (secs % 3600) / 60
        let s = secs % 60
        if h > 0 { return "\(h)h \(m)m" }
        if m > 0 { return "\(m)m \(s)s" }
        return "\(s)s"
    }
}
