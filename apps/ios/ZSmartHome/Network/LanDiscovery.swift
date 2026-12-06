import Foundation
import Darwin

/// Discovers `_http._tcp.` devices (such as `garage-xxxx.local`) on the local LAN via Bonjour/mDNS.
final class LanDiscovery: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    @Published var isSearching: Bool = false
    @Published var devices: [DiscoveredDevice] = []

    private var browser: NetServiceBrowser?
    private var pendingServices: [NetService] = []

    func start() {
        stop()
        devices = []
        isSearching = true
        let b = NetServiceBrowser()
        b.delegate = self
        browser = b
        b.searchForServices(ofType: "_http._tcp.", inDomain: "local.")
    }

    func stop() {
        browser?.stop()
        browser = nil
        for s in pendingServices {
            s.stop()
            s.delegate = nil
        }
        pendingServices.removeAll()
        isSearching = false
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        service.delegate = self
        pendingServices.append(service)
        service.resolve(withTimeout: 4.0)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        DispatchQueue.main.async {
            self.isSearching = false
        }
    }

    func netServiceDidResolveAddress(_ sender: NetService) {
        let host = Self.extractIPv4(from: sender.addresses) ?? sender.hostName?.trimmingCharacters(in: CharacterSet(charactersIn: ".")) ?? ""
        guard !host.isEmpty else { return }
        let dev = DiscoveredDevice(
            id: "\(sender.name)-\(host)",
            name: sender.name,
            host: host,
            port: sender.port > 0 ? sender.port : 80
        )
        DispatchQueue.main.async {
            if !self.devices.contains(where: { $0.host == dev.host }) {
                // Keep garage* devices at the top of the list
                if dev.name.lowercased().contains("garage") {
                    self.devices.insert(dev, at: 0)
                } else {
                    self.devices.append(dev)
                }
            }
        }
    }

    private static func extractIPv4(from addresses: [Data]?) -> String? {
        guard let addresses else { return nil }
        for data in addresses {
            let ip: String? = data.withUnsafeBytes { rawBuf in
                guard let base = rawBuf.baseAddress else { return nil }
                let sa = base.assumingMemoryBound(to: sockaddr.self).pointee
                guard sa.sa_family == sa_family_t(AF_INET) else { return nil }
                var addr = base.assumingMemoryBound(to: sockaddr_in.self).pointee.sin_addr
                var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                guard inet_ntop(AF_INET, &addr, &buf, socklen_t(INET_ADDRSTRLEN)) != nil else {
                    return nil
                }
                return String(cString: buf)
            }
            if let ip, !ip.isEmpty {
                return ip
            }
        }
        return nil
    }
}
