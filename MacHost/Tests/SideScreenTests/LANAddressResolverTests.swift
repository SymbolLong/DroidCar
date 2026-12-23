import XCTest
@testable import SideScreen

final class LANAddressResolverTests: XCTestCase {
    func testReturnsValidPrivateLANIPv4WhenOnNetwork() {
        guard let ip = LANAddressResolver.primaryIPv4() else { return }
        XCTAssertTrue(LANAddressResolver.isPrivateLANIPv4(ip), "Expected private RFC 1918 LAN IPv4, got \(ip)")
        XCTAssertFalse(LANAddressResolver.isLoopback(ip), "Must skip loopback")
    }

    func testIsLoopbackHelper() {
        XCTAssertTrue(LANAddressResolver.isLoopback("127.0.0.1"))
        XCTAssertTrue(LANAddressResolver.isLoopback("::1"))
        XCTAssertTrue(LANAddressResolver.isLoopback("::ffff:127.0.0.1"))
        XCTAssertFalse(LANAddressResolver.isLoopback("192.168.1.42"))
        XCTAssertFalse(LANAddressResolver.isLoopback("10.0.0.5"))
    }

    func testIsLinkLocalHelper() {
        XCTAssertTrue(LANAddressResolver.isLinkLocal("169.254.1.1"))
        XCTAssertFalse(LANAddressResolver.isLinkLocal("192.168.1.42"))
    }

    func testPrivateLANIPv4Ranges() {
        XCTAssertTrue(LANAddressResolver.isPrivateLANIPv4("10.0.0.1"))
        XCTAssertTrue(LANAddressResolver.isPrivateLANIPv4("10.255.255.254"))
        XCTAssertTrue(LANAddressResolver.isPrivateLANIPv4("172.16.0.1"))
        XCTAssertTrue(LANAddressResolver.isPrivateLANIPv4("172.31.255.254"))
        XCTAssertTrue(LANAddressResolver.isPrivateLANIPv4("192.168.0.1"))
        XCTAssertTrue(LANAddressResolver.isPrivateLANIPv4("192.168.1.42"))
        XCTAssertTrue(LANAddressResolver.isPrivateLANIPv4("::ffff:192.168.1.42"))
        XCTAssertTrue(LANAddressResolver.isPrivateLANIPv4("::ffff:10.0.0.5%en0"))

        // Reject public IPs, CGNAT/Tailscale, link-local, loopback, invalid strings
        XCTAssertFalse(LANAddressResolver.isPrivateLANIPv4("1.1.1.1"))
        XCTAssertFalse(LANAddressResolver.isPrivateLANIPv4("8.8.8.8"))
        XCTAssertFalse(LANAddressResolver.isPrivateLANIPv4("100.79.145.96"))
        XCTAssertFalse(LANAddressResolver.isPrivateLANIPv4("172.15.255.255"))
        XCTAssertFalse(LANAddressResolver.isPrivateLANIPv4("172.32.0.1"))
        XCTAssertFalse(LANAddressResolver.isPrivateLANIPv4("169.254.1.1"))
        XCTAssertFalse(LANAddressResolver.isPrivateLANIPv4("127.0.0.1"))
        XCTAssertFalse(LANAddressResolver.isPrivateLANIPv4("example.com"))
    }

    func testAllowedLANOrLoopback() {
        XCTAssertTrue(LANAddressResolver.isAllowedLANOrLoopback("127.0.0.1"))
        XCTAssertTrue(LANAddressResolver.isAllowedLANOrLoopback("::1"))
        XCTAssertTrue(LANAddressResolver.isAllowedLANOrLoopback("::ffff:192.168.1.10"))
        XCTAssertFalse(LANAddressResolver.isAllowedLANOrLoopback("8.8.8.8"))
        XCTAssertFalse(LANAddressResolver.isAllowedLANOrLoopback("100.79.145.96"))
        XCTAssertFalse(LANAddressResolver.isAllowedLANOrLoopback("2001:db8::1"))
    }
}

extension LANAddressResolverTests {
    private typealias Interface = LANAddressResolver.Interface

    func testWiFiIsPrimaryAndVPNAddressesAreDisabled() {
        let interfaces = [Interface(name: "en0", ip: "192.168.0.95"), Interface(name: "utun4", ip: "100.79.145.96")]
        XCTAssertEqual(LANAddressResolver.primary(in: interfaces), "192.168.0.95")
        XCTAssertEqual(LANAddressResolver.vpnAddresses(in: interfaces), [])
    }

    func testTunnelAndPublicIPsAreNeverSelectedAsPrimary() {
        let tunnelOnly = [Interface(name: "utun4", ip: "10.8.0.2"), Interface(name: "utun5", ip: "100.79.145.96")]
        XCTAssertNil(LANAddressResolver.primary(in: tunnelOnly))

        let publicOnly = [Interface(name: "en0", ip: "203.0.113.10")]
        XCTAssertNil(LANAddressResolver.primary(in: publicOnly))

        let mixed = [Interface(name: "en0", ip: "203.0.113.10"), Interface(name: "en5", ip: "192.168.50.2")]
        XCTAssertEqual(LANAddressResolver.primary(in: mixed), "192.168.50.2")
    }

    func testTunnelNames() {
        for name in ["utun0", "utun12", "ipsec0", "ppp0", "tun0", "tap1"] {
            XCTAssertTrue(LANAddressResolver.isTunnel(name), name)
        }
        for name in ["en0", "en5", "bridge100", "awdl0", "lo0", "llw0"] {
            XCTAssertFalse(LANAddressResolver.isTunnel(name), name)
        }
    }
}
