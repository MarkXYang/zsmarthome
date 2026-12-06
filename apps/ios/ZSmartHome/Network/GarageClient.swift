import Foundation

enum GarageClientError: LocalizedError {
    case invalidHost
    case unauthorized
    case busy
    case rateLimited
    case httpError(Int)
    case invalidJSON

    var errorDescription: String? {
        switch self {
        case .invalidHost: return "Invalid host or IP address"
        case .unauthorized: return "Unauthorized (401) — check token in Settings"
        case .busy: return "Relay pulse active (409)"
        case .rateLimited: return "Rate limited — wait 2s (429)"
        case .httpError(let code): return "HTTP \(code)"
        case .invalidJSON: return "Invalid JSON response"
        }
    }
}

final class GarageClient: NSObject, URLSessionWebSocketDelegate {
    private let onDoorUpdate: (DoorStatus) -> Void
    private let onWsStateChange: (Bool) -> Void
    private let onAuthError: () -> Void

    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 4.0
        cfg.timeoutIntervalForResource = 8.0
        cfg.waitsForConnectivity = false
        return URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    }()

    private var wsTask: URLSessionWebSocketTask?
    private(set) var isWsConnected: Bool = false

    init(
        onDoorUpdate: @escaping (DoorStatus) -> Void,
        onWsStateChange: @escaping (Bool) -> Void,
        onAuthError: @escaping () -> Void
    ) {
        self.onDoorUpdate = onDoorUpdate
        self.onWsStateChange = onWsStateChange
        self.onAuthError = onAuthError
        super.init()
    }

    func connectWebSocket(host: String, token: String) {
        disconnectWebSocket()
        guard let url = EndpointBuilder.webSocketURL(host: host, token: token) else { return }

        var req = URLRequest(url: url)
        req.timeoutInterval = 4.0
        if !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let task = session.webSocketTask(with: req)
        wsTask = task
        task.resume()
        receiveNextMessage(on: task)
    }

    func disconnectWebSocket() {
        isWsConnected = false
        wsTask?.cancel(with: .normalClosure, reason: nil)
        wsTask = nil
        onWsStateChange(false)
    }

    private func receiveNextMessage(on task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            guard let self, self.wsTask === task else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    if let status = DoorParser.parseDoorJSON(text) {
                        self.onDoorUpdate(status)
                    }
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8),
                       let status = DoorParser.parseDoorJSON(text) {
                        self.onDoorUpdate(status)
                    }
                @unknown default:
                    break
                }
                self.receiveNextMessage(on: task)
            case .failure:
                self.isWsConnected = false
                self.onWsStateChange(false)
            }
        }
    }

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        guard wsTask === webSocketTask else { return }
        isWsConnected = true
        onWsStateChange(true)
    }

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        guard wsTask === webSocketTask else { return }
        isWsConnected = false
        onWsStateChange(false)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard wsTask === task else { return }
        isWsConnected = false
        onWsStateChange(false)
        if let httpResp = task.response as? HTTPURLResponse, httpResp.statusCode == 401 {
            onAuthError()
        }
    }

    func fetchDoor(host: String) async throws -> DoorStatus {
        guard let url = EndpointBuilder.doorURL(host: host) else {
            throw GarageClientError.invalidHost
        }
        let (data, resp) = try await session.data(from: url)
        guard let http = resp as? HTTPURLResponse else {
            throw GarageClientError.invalidJSON
        }
        guard (200..<300).contains(http.statusCode) else {
            throw GarageClientError.httpError(http.statusCode)
        }
        guard let text = String(data: data, encoding: .utf8),
              let parsed = DoorParser.parseDoorJSON(text) else {
            throw GarageClientError.invalidJSON
        }
        return parsed
    }

    func fetchTelemetry(host: String) async throws -> DeviceTelemetry {
        guard let url = EndpointBuilder.statusURL(host: host) else {
            throw GarageClientError.invalidHost
        }
        let (data, resp) = try await session.data(from: url)
        guard let http = resp as? HTTPURLResponse else {
            throw GarageClientError.invalidJSON
        }
        guard (200..<300).contains(http.statusCode) else {
            throw GarageClientError.httpError(http.statusCode)
        }
        guard let text = String(data: data, encoding: .utf8),
              let parsed = DoorParser.parseTelemetryJSON(text) else {
            throw GarageClientError.invalidJSON
        }
        return parsed
    }

    /// Sends a command over the open WebSocket if connected (zero extra TCP sockets on ESP8266),
    /// otherwise falls back to HTTP POST `/api/door` and returns the immediate state JSON.
    func sendCommand(host: String, token: String, cmd: String) async throws -> DoorStatus? {
        if isWsConnected, let task = wsTask {
            do {
                try await task.send(.string(cmd))
                return nil
            } catch {
                // Fall through to HTTP POST
                isWsConnected = false
                onWsStateChange(false)
            }
        }

        guard let url = EndpointBuilder.commandURL(host: host, token: token, cmd: cmd) else {
            throw GarageClientError.invalidHost
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = Data("{\"cmd\":\"\(cmd)\"}".utf8)

        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw GarageClientError.invalidJSON
        }
        switch http.statusCode {
        case 200..<300:
            if let text = String(data: data, encoding: .utf8) {
                return DoorParser.parseDoorJSON(text)
            }
            return nil
        case 401:
            onAuthError()
            throw GarageClientError.unauthorized
        case 409:
            throw GarageClientError.busy
        case 429:
            throw GarageClientError.rateLimited
        default:
            throw GarageClientError.httpError(http.statusCode)
        }
    }
}
