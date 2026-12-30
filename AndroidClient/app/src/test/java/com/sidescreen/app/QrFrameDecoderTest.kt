package com.sidescreen.app

import com.google.zxing.BarcodeFormat
import com.google.zxing.EncodeHintType
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class QrFrameDecoderTest {
    private val decoder = QrFrameDecoder()
    private val sampleUrl =
        "sidescreen://192.168.88.93:54321?t=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA" +
            "&name=%E5%BC%A0%E5%9C%A3%E9%BE%99%E7%9A%84MacBook%20Pro"

    @Test
    fun decodesCenteredDenseUtf8PairingQrSurroundedByDarkUiClutter() {
        val frameWidth = 1280
        val frameHeight = 720
        val yPlane = ByteArray(frameWidth * frameHeight) { idx ->
            // Simulate dark macOS window background with noisy horizontal stripes around the QR.
            if ((idx / frameWidth) % 6 == 0) 70.toByte() else 24.toByte()
        }
        drawQr(
            target = yPlane,
            frameWidth = frameWidth,
            frameHeight = frameHeight,
            content = sampleUrl,
            left = 460,
            top = 180,
            modulePixels = 6,
            darkLuma = 20,
            lightLuma = 235,
        )

        assertEquals(sampleUrl, decoder.decode(yPlane, frameWidth, frameHeight))
    }

    @Test
    fun decodesOffCenterQrViaFullFrameFallback() {
        val frameWidth = 1280
        val frameHeight = 720
        val yPlane = ByteArray(frameWidth * frameHeight) { 30.toByte() }
        // Place QR outside the center crop so only the full-frame pass can find it.
        drawQr(
            target = yPlane,
            frameWidth = frameWidth,
            frameHeight = frameHeight,
            content = sampleUrl,
            left = 40,
            top = 60,
            modulePixels = 6,
            darkLuma = 15,
            lightLuma = 240,
        )

        assertEquals(sampleUrl, decoder.decode(yPlane, frameWidth, frameHeight))
    }

    @Test
    fun decodesLowContrastBacklitMonitorQr() {
        val frameWidth = 1280
        val frameHeight = 720
        val yPlane = ByteArray(frameWidth * frameHeight) { 120.toByte() }
        drawQr(
            target = yPlane,
            frameWidth = frameWidth,
            frameHeight = frameHeight,
            content = sampleUrl,
            left = 480,
            top = 200,
            modulePixels = 5,
            darkLuma = 85,
            lightLuma = 195,
        )

        assertEquals(sampleUrl, decoder.decode(yPlane, frameWidth, frameHeight))
    }

    @Test
    fun handlesInvalidBuffersSafely() {
        assertNull(decoder.decode(ByteArray(0), 0, 0))
        assertNull(decoder.decode(ByteArray(10), 100, 100))
    }

    private fun drawQr(
        target: ByteArray,
        frameWidth: Int,
        frameHeight: Int,
        content: String,
        left: Int,
        top: Int,
        modulePixels: Int,
        darkLuma: Int,
        lightLuma: Int,
    ) {
        val hints =
            mapOf(
                EncodeHintType.ERROR_CORRECTION to ErrorCorrectionLevel.L,
                EncodeHintType.MARGIN to 4,
            )
        val matrix = QRCodeWriter().encode(content, BarcodeFormat.QR_CODE, 0, 0, hints)
        for (my in 0 until matrix.height) {
            for (mx in 0 until matrix.width) {
                val luma = if (matrix.get(mx, my)) darkLuma.toByte() else lightLuma.toByte()
                val startY = top + my * modulePixels
                val startX = left + mx * modulePixels
                for (dy in 0 until modulePixels) {
                    val py = startY + dy
                    if (py !in 0 until frameHeight) continue
                    val rowOffset = py * frameWidth
                    for (dx in 0 until modulePixels) {
                        val px = startX + dx
                        if (px in 0 until frameWidth) {
                            target[rowOffset + px] = luma
                        }
                    }
                }
            }
        }
    }
}
