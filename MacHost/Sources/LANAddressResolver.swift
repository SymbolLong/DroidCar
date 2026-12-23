import Foundation
import Darwin

enum LANAddressResolver {
    struct Interface: Equatable {
        let name: String
        let ip: String
    }

    /// Returns the first private RFC 1918 LAN IPv4 address on a non-tunnel interface,
    /// preferring `en0` (typical Wi-Fi / Ethernet), then other `en*` interfaces.
    static func primaryIPv4() -> String? {
        primary(in: ipv4Interfaces())
    }

    /// VPN / cross-network addresses are intentionally disabled in DroidCar so the
    /// host stays strictly reachable inside the local network.
    static func vpnIPv4s() -> [String] {
        []
    }

    static func primary(in interfaces: [Interface]) -> String? {
        let lanInterfaces = interfaces.filter { !isTunnel($0.name) && isPrivateLANIPv4($0.ip) }
        if let en0 = lanInterfaces.first(where: { $0.name == "en0" }) { return en0.ip }
        if let enN = lanInterfaces.first(where: { $0.name.hasPrefix("en") }) { return enN.ip }
        return lanInterfaces.first?.ip
    }

    /// Always empty: VPN tunnel addresses are never advertised.
    static func vpnAddresses(in interfaces: [Interface]) -> [String] {
        []
    }

    /// Interface names macOS gives VPN tunnels: utun (Tailscale, WireGuard,
    /// most VPN apps), ipsec and ppp (built-in VPN types), tun/tap.
    static func isTunnel(_ name: String) -> Bool {
        ["utun", "ipsec", "ppp", "tun", "tap"].contains { name.hasPrefix($0) }
    }

    /// Strips IPv6 zone scopes ("%en0") and IPv4-mapped IPv6 prefixes ("::ffff:").
    static func normalizeAddress(_ raw: String) -> String {
        let withoutScope = raw.split(separator: "%").first.map(String.init) ?? raw
        let lower = withoutScope.lowercased()
        if lower.hasPrefix("::ffff:") {
            return String(withoutScope.dropFirst(7))
        }
        return withoutScope
    }

    /// Strict RFC 1918 private LAN IPv4 check:
    /// 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16.
    /// Excludes public IPs, CGNAT/Tailscale (100.64.0.0/10), loopback, and link-local.
    static func isPrivateLANIPv4(_ ip: String) -> Bool {
        let normalized = normalizeAddress(ip)
        let parts = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return false }
        let octets = parts.compactMap { Int($0) }
        guard octets.count == 4, octets.allSatisfy({ (0...255).contains($0) }) else { return false }
        if octets[0] == 10 { return true }
        if octets[0] == 172 && (16...31).contains(octets[1]) { return true }
        if octets[0] == 192 && octets[1] == 168 { return true }
        return false
    }

    /// Allowed endpoints for DroidCar: loopback (USB ADB reverse) or RFC 1918 LAN IPv4.
    static func isAllowedLANOrLoopback(_ ip: String) -> Bool {
        let normalized = normalizeAddress(ip)
        return isLoopback(normalized) || isPrivateLANIPv4(normalized)
    }

    /// Every up, non-loopback, non-link-local, non-tunnel RFC 1918 IPv4 address with its interface.
    static func ipv4Interfaces() -> [Interface] {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else { return [] }
        defer { freeifaddrs(ifaddrPtr) }

        var interfaces: [Interface] = []
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = ptr {
            let flags = Int32(cur.pointee.ifa_flags)
            if let addr = cur.pointee.ifa_addr {
                let family = addr.pointee.sa_family
                if (flags & IFF_UP) != 0,
                   (flags & IFF_LOOPBACK) == 0,
                   family == sa_family_t(AF_INET) {
                    var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    let rc = getnameinfo(
                        addr,
                        socklen_t(addr.pointee.sa_len),
                        &host, socklen_t(host.count),
                        nil, 0,
                        NI_NUMERICHOST
                    )
                    if rc == 0, let ip = String(validatingUTF8: host),
                       !isLoopback(ip), !isLinkLocal(ip) {
                        let name = String(cString: cur.pointee.ifa_name)
                        if !isTunnel(name), isPrivateLANIPv4(ip) {
                            interfaces.append(Interface(name: name, ip: ip))
                        }
                    }
                }
            }
            ptr = cur.pointee.ifa_next
        }
        return interfaces
    }

    static func isLoopback(_ ip: String) -> Bool {
        let normalized = normalizeAddress(ip)
        return normalized == "127.0.0.1" || normalized == "::1" || normalized.hasPrefix("127.")
    }

    static func isLinkLocal(_ ip: String) -> Bool {
        normalizeAddress(ip).hasPrefix("169.254.")
    }
}
