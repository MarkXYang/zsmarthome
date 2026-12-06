import Foundation

enum DoorState: String, CaseIterable, Equatable {
    case closed
    case open
    case opening
    case closing
    case fault
    case unknown

    var isTransit: Bool {
        self == .opening || self == .closing
    }

    var primaryCommand: String {
        switch self {
        case .closed: return "open"
        case .open: return "close"
        default: return "toggle"
        }
    }

    var primaryLabel: String {
        switch self {
        case .closed: return "Open Door"
        case .open: return "Close Door"
        case .opening, .closing: return "Stop / Reverse"
        default: return "Toggle Door"
        }
    }

    var displayTitle: String {
        rawValue.uppercased()
    }
}

enum DoorSource: String, Equatable {
    case assumed
    case sensor
}

struct DoorStatus: Equatable {
    var state: DoorState = .unknown
    var source: DoorSource = .assumed
}

struct DeviceTelemetry: Equatable {
    var hostname: String = ""
    var ip: String = ""
    var uptimeMs: Int64 = 0
    var heapFree: Int = 0
    var stackOk: Bool = true
    var httpReqs: Int = 0
    var wsSessions: Int = 0
}

struct DiscoveredDevice: Identifiable, Equatable {
    let id: String
    let name: String
    let host: String
    let port: Int
}

enum EndpointBuilder {
    static func cleanHost(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("http://") {
            s = String(s.dropFirst(7))
        } else if s.lowercased().hasPrefix("https://") {
            s = String(s.dropFirst(8))
        }
        while s.hasSuffix("/") {
            s.removeLast()
        }
        return s
    }

    static func doorURL(host: String) -> URL? {
        let h = cleanHost(host)
        guard !h.isEmpty else { return nil }
        return URL(string: "http://\(h)/api/door")
    }

    static func statusURL(host: String) -> URL? {
        let h = cleanHost(host)
        guard !h.isEmpty else { return nil }
        return URL(string: "http://\(h)/api/status")
    }

    static func commandURL(host: String, token: String, cmd: String) -> URL? {
        let h = cleanHost(host)
        guard !h.isEmpty else { return nil }
        if token.isEmpty {
            return URL(string: "http://\(h)/api/door?c=\(cmd)")
        }
        // Firmware compares raw query bytes; keep token unencoded (e.g. '@') as in Android/CLI clients.
        return URL(string: "http://\(h)/api/door?t=\(token)&c=\(cmd)")
    }

    static func webSocketURL(host: String, token: String) -> URL? {
        let h = cleanHost(host)
        guard !h.isEmpty else { return nil }
        if token.isEmpty {
            return URL(string: "ws://\(h)/ws")
        }
        return URL(string: "ws://\(h)/ws?t=\(token)")
    }
}

enum DoorParser {
    static func parseDoorJSON(_ raw: String) -> DoorStatus? {
        guard let data = raw.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let stateStr = obj["state"] as? String,
              !stateStr.isEmpty else {
            return nil
        }

        let state = DoorState(rawValue: stateStr.lowercased()) ?? .unknown
        let sourceStr = (obj["source"] as? String ?? "assumed").lowercased()
        let source: DoorSource = (sourceStr == "sensor") ? .sensor : .assumed
        return DoorStatus(state: state, source: source)
    }

    static func parseTelemetryJSON(_ raw: String) -> DeviceTelemetry? {
        guard let data = raw.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              obj["ip"] != nil || obj["uptime_ms"] != nil else {
            return nil
        }

        return DeviceTelemetry(
            hostname: obj["hostname"] as? String ?? "",
            ip: obj["ip"] as? String ?? "",
            uptimeMs: (obj["uptime_ms"] as? NSNumber)?.int64Value ?? 0,
            heapFree: (obj["heap_free"] as? NSNumber)?.intValue ?? 0,
            stackOk: (obj["stack_ok"] as? Bool) ?? true,
            httpReqs: (obj["http_reqs"] as? NSNumber)?.intValue ?? 0,
            wsSessions: (obj["ws_sessions"] as? NSNumber)?.intValue ?? 0
        )
    }
}
