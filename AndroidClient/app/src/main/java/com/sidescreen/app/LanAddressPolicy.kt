package com.sidescreen.app

import java.net.InetAddress

/**
 * Enforces DroidCar's strict LAN-only security boundary on Android.
 *
 * Only numeric RFC 1918 private LAN IPv4 addresses (10.0.0.0/8, 172.16.0.0/12,
 * 192.168.0.0/16) and IPv4 loopback (127.0.0.0/8, used by USB ADB reverse) are
 * permitted. Hostnames, public IPs, CGNAT/VPN ranges (e.g. 100.64.0.0/10), and
 * link-local addresses are rejected without issuing any DNS query.
 */
object LanAddressPolicy {
    fun parseIpv4Octets(host: String): IntArray? {
        val trimmed = host.trim()
        val parts = trimmed.split('.')
        if (parts.size != 4) return null
        val octets = IntArray(4)
        for (i in 0 until 4) {
            val part = parts[i]
            if (part.isEmpty() || part.length > 3 || !part.all { it.isDigit() }) return null
            val value = part.toIntOrNull() ?: return null
            if (value !in 0..255) return null
            octets[i] = value
        }
        return octets
    }

    fun isPrivateLanIpv4(host: String): Boolean {
        val o = parseIpv4Octets(host) ?: return false
        return o[0] == 10 ||
            (o[0] == 172 && o[1] in 16..31) ||
            (o[0] == 192 && o[1] == 168)
    }

    fun isLoopbackIpv4(host: String): Boolean {
        val o = parseIpv4Octets(host) ?: return false
        return o[0] == 127
    }

    fun isAllowedTarget(host: String): Boolean = isPrivateLanIpv4(host) || isLoopbackIpv4(host)

    /**
     * Builds an [InetAddress] strictly from numeric IPv4 octets without ever
     * triggering a DNS lookup, returning null if [host] is outside the LAN/loopback policy.
     */
    fun resolveAllowedAddress(host: String): InetAddress? {
        val o = parseIpv4Octets(host) ?: return null
        val allowed = o[0] == 127 || o[0] == 10 || (o[0] == 172 && o[1] in 16..31) || (o[0] == 192 && o[1] == 168)
        if (!allowed) return null
        return InetAddress.getByAddress(byteArrayOf(o[0].toByte(), o[1].toByte(), o[2].toByte(), o[3].toByte()))
    }
}
