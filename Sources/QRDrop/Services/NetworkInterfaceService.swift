import Darwin
import Foundation

struct NetworkInterface: Identifiable, Equatable, Hashable, Sendable {
    let name: String
    let ipAddress: String
    let priority: Int

    var id: String { "\(name):\(ipAddress)" }

    var displayName: String {
        switch name {
        case "en0":
            return "\(L10n.text(.nicEn0Label)) · \(ipAddress)"
        case "en1":
            return "en1 · \(ipAddress)"
        default:
            return "\(name) · \(ipAddress)"
        }
    }
}

enum NetworkInterfaceService {
    /// Enumerate active non-loopback, non-link-local IPv4 network interfaces.
    /// Priority order: en0 > en1 > private RFC1918 ranges > other IPv4 interfaces.
    static func availableInterfaces() -> [NetworkInterface] {
        var ifaddrPointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPointer) == 0, let firstAddr = ifaddrPointer else {
            return []
        }
        defer { freeifaddrs(ifaddrPointer) }

        var results: [NetworkInterface] = []
        var seen: Set<String> = []

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = cursor {
            defer { cursor = current.pointee.ifa_next }

            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            guard isUp, !isLoopback, let addr = current.pointee.ifa_addr else {
                continue
            }

            guard addr.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }

            let name = String(cString: current.pointee.ifa_name)
            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let status = getnameinfo(
                addr,
                socklen_t(addr.pointee.sa_len),
                &hostname,
                socklen_t(hostname.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            guard status == 0 else {
                continue
            }

            let ip = String(cString: hostname)
            guard shouldIncludeIPv4(ip) else {
                continue
            }

            let uniqueKey = "\(name):\(ip)"
            guard seen.insert(uniqueKey).inserted else {
                continue
            }

            let priority = interfacePriority(name: name, ip: ip)
            results.append(NetworkInterface(name: name, ipAddress: ip, priority: priority))
        }

        return results.sorted { lhs, rhs in
            if lhs.priority != rhs.priority {
                return lhs.priority < rhs.priority
            }
            if lhs.name != rhs.name {
                return lhs.name < rhs.name
            }
            return lhs.ipAddress < rhs.ipAddress
        }
    }

    static func preferredInterface(from interfaces: [NetworkInterface]? = nil) -> NetworkInterface? {
        (interfaces ?? availableInterfaces()).first
    }

    static func shouldIncludeIPv4(_ ip: String) -> Bool {
        guard let octets = parseIPv4Octets(ip) else { return false }
        // Exclude loopback (127.0.0.0/8) and link-local (169.254.0.0/16) and unspecified (0.0.0.0)
        if octets.0 == 127 { return false }
        if octets.0 == 0 { return false }
        if octets.0 == 169 && octets.1 == 254 { return false }
        return true
    }

    static func isPrivateIPv4(_ ip: String) -> Bool {
        guard let octets = parseIPv4Octets(ip) else { return false }
        if octets.0 == 10 { return true }
        if octets.0 == 172 && (16...31).contains(octets.1) { return true }
        if octets.0 == 192 && octets.1 == 168 { return true }
        return false
    }

    static func interfacePriority(name: String, ip: String) -> Int {
        if name == "en0" { return 0 }
        if name == "en1" { return 1 }
        if isPrivateIPv4(ip) { return 2 }
        return 3
    }

    private static func parseIPv4Octets(_ ip: String) -> (Int, Int, Int, Int)? {
        let parts = ip.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4,
              let a = Int(parts[0]), (0...255).contains(a),
              let b = Int(parts[1]), (0...255).contains(b),
              let c = Int(parts[2]), (0...255).contains(c),
              let d = Int(parts[3]), (0...255).contains(d) else {
            return nil
        }
        return (a, b, c, d)
    }
}
