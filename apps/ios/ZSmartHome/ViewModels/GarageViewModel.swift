import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@MainActor
final class GarageViewModel: ObservableObject {
    @Published var host: String
    @Published var token: String
    @Published var door: DoorStatus = DoorStatus()
    @Published var telemetry: DeviceTelemetry?
    @Published var wsConnected: Bool = false
    @Published var isBusy: Bool = false
    @Published var statusMessage: String?
    @Published var errorMessage: String?
    @Published var showCloseConfirm: Bool = false

    private let hostKey = "zsmarthome.garage.host"
    private let tokenKey = "zsmarthome.garage.token"

    private var client: GarageClient?
    private var transitPollTask: Task<Void, Never>?

    init() {
        let savedHost = UserDefaults.standard.string(forKey: hostKey) ?? "garage.local"
        let savedToken = UserDefaults.standard.string(forKey: tokenKey) ?? ""
        self.host = savedHost
        self.token = savedToken

        self.client = GarageClient(
            onDoorUpdate: { [weak self] status in
                Task { @MainActor in
                    self?.applyDoorUpdate(status)
                }
            },
            onWsStateChange: { [weak self] connected in
                Task { @MainActor in
                    self?.wsConnected = connected
                }
            },
            onAuthError: { [weak self] in
                Task { @MainActor in
                    self?.errorMessage = "Unauthorized (401) — check token in Settings"
                }
            }
        )
    }

    func onAppear() {
        connectAndRefresh()
    }

    func onDisappear() {
        transitPollTask?.cancel()
        transitPollTask = nil
        client?.disconnectWebSocket()
    }

    func saveSettings(newHost: String, newToken: String) {
        let cleaned = EndpointBuilder.cleanHost(newHost)
        host = cleaned.isEmpty ? "garage.local" : cleaned
        token = newToken.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(host, forKey: hostKey)
        UserDefaults.standard.set(token, forKey: tokenKey)
        errorMessage = nil
        statusMessage = "Saved \(host)"
        connectAndRefresh()
    }

    func connectAndRefresh() {
        client?.connectWebSocket(host: host, token: token)
        Task {
            await refresh()
        }
    }

    func refresh() async {
        guard let client else { return }
        do {
            let status = try await client.fetchDoor(host: host)
            applyDoorUpdate(status)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }

        if let tel = try? await client.fetchTelemetry(host: host) {
            telemetry = tel
        }
    }

    func requestPrimaryAction() {
        let cmd = door.state.primaryCommand
        if cmd == "close" {
            showCloseConfirm = true
        } else {
            sendCommand(cmd)
        }
    }

    func confirmClose() {
        showCloseConfirm = false
        sendCommand("close")
    }

    func sendCommand(_ cmd: String) {
        guard let client, !isBusy else { return }
        triggerHaptic()
        isBusy = true
        errorMessage = nil
        statusMessage = nil

        Task {
            defer { isBusy = false }
            do {
                if let immediate = try await client.sendCommand(host: host, token: token, cmd: cmd) {
                    applyDoorUpdate(immediate)
                }
                statusMessage = "Sent \(cmd)"
                if !wsConnected {
                    startTransitPolling()
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func applyDoorUpdate(_ status: DoorStatus) {
        door = status
        if status.state.isTransit && !wsConnected {
            startTransitPolling()
        } else if !status.state.isTransit {
            transitPollTask?.cancel()
            transitPollTask = nil
        }
    }

    private func startTransitPolling() {
        transitPollTask?.cancel()
        transitPollTask = Task {
            for _ in 0..<25 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled || wsConnected { break }
                guard let client else { break }
                if let st = try? await client.fetchDoor(host: host) {
                    door = st
                    if !st.state.isTransit { break }
                }
            }
        }
    }

    private func triggerHaptic() {
        #if canImport(UIKit)
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.impactOccurred()
        #endif
    }
}
