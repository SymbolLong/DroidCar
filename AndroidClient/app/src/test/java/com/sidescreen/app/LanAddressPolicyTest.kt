package com.sidescreen.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LanAddressPolicyTest {
    @Test
    fun acceptsRfc1918PrivateLanAddresses() {
        assertTrue(LanAddressPolicy.isPrivateLanIpv4("10.0.0.1"))
        assertTrue(LanAddressPolicy.isPrivateLanIpv4("172.16.0.5"))
        assertTrue(LanAddressPolicy.isPrivateLanIpv4("172.31.255.254"))
        assertTrue(LanAddressPolicy.isPrivateLanIpv4("192.168.1.24"))
        assertNotNull(LanAddressPolicy.resolveAllowedAddress("192.168.1.24"))
    }

    @Test
    fun acceptsLoopbackForUsbMode() {
        assertTrue(LanAddressPolicy.isLoopbackIpv4("127.0.0.1"))
        assertTrue(LanAddressPolicy.isAllowedTarget("127.0.0.1"))
        assertEquals("127.0.0.1", LanAddressPolicy.resolveAllowedAddress("127.0.0.1")?.hostAddress)
    }

    @Test
    fun rejectsPublicVpnHostnamesAndLinkLocal() {
        val rejected =
            listOf(
                "1.1.1.1",
                "8.8.8.8",
                "100.79.145.96", // CGNAT / Tailscale
                "172.15.0.1",
                "172.32.0.1",
                "169.254.1.1",
                "example.com",
                "localhost",
                "192.168.1.256",
                "",
            )
        for (host in rejected) {
            assertFalse("Should reject $host as LAN", LanAddressPolicy.isPrivateLanIpv4(host))
            assertNull("Should refuse to resolve $host", LanAddressPolicy.resolveAllowedAddress(host))
        }
    }
}
