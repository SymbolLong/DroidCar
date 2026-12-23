package com.sidescreen.app

import org.junit.Assert.assertEquals
import org.junit.Test

class PairingAltHostsTest {
    private val lan = "192.168.0.95"

    @Test fun anOlderMacSendsNone() {
        assertEquals(emptyList<String>(), PairingURL.parseAltHosts(null, lan))
        assertEquals(emptyList<String>(), PairingURL.parseAltHosts("", lan))
    }

    @Test fun onlyPrivateLanAddressesAreKeptInOrder() {
        assertEquals(listOf("10.8.0.2"), PairingURL.parseAltHosts("100.79.145.96,10.8.0.2,8.8.8.8", lan))
    }

    @Test fun repeatsThePrimaryAndNonLanJunkAreDropped() {
        assertEquals(
            listOf("192.168.1.50"),
            PairingURL.parseAltHosts(" 192.168.1.50 ,$lan,192.168.1.50,100.79.145.96,evil host,a/b", lan),
        )
    }

    @Test fun theListIsCapped() {
        val many = (1..9).joinToString(",") { "10.0.0.$it" }
        assertEquals(4, PairingURL.parseAltHosts(many, lan).size)
    }
}
