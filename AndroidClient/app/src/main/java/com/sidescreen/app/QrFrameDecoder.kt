package com.sidescreen.app

import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.MultiFormatReader
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.ReaderException
import com.google.zxing.common.GlobalHistogramBinarizer
import com.google.zxing.common.HybridBinarizer
import java.util.EnumMap

/**
 * Pure-offline ZXing QR frame decoder tuned for scanning computer monitors with
 * tablet rear cameras (handles dense UTF-8 URLs, dark-window glare, and moire).
 */
internal class QrFrameDecoder {
    private val reader =
        MultiFormatReader().apply {
            val hints = EnumMap<DecodeHintType, Any>(DecodeHintType::class.java)
            hints[DecodeHintType.POSSIBLE_FORMATS] = listOf(BarcodeFormat.QR_CODE)
            hints[DecodeHintType.TRY_HARDER] = true
            hints[DecodeHintType.CHARACTER_SET] = "UTF-8"
            setHints(hints)
        }

    fun decode(
        luminance: ByteArray,
        width: Int,
        height: Int,
    ): String? {
        if (width <= 0 || height <= 0 || luminance.size < width * height) return null

        // 1. Center crop first: isolates the target reticle from surrounding Mac window text/glare.
        val cropSize = (minOf(width, height) * CENTER_CROP_RATIO).toInt().coerceAtLeast(1)
        val cropLeft = (width - cropSize) / 2
        val cropTop = (height - cropSize) / 2
        val centerSource =
            PlanarYUVLuminanceSource(
                luminance,
                width,
                height,
                cropLeft,
                cropTop,
                cropSize,
                cropSize,
                false,
            )
        decodeSource(centerSource)?.let { return it }

        // 2. Full-frame fallback: handles QR codes held very close or off-center.
        val fullSource =
            PlanarYUVLuminanceSource(
                luminance,
                width,
                height,
                0,
                0,
                width,
                height,
                false,
            )
        return decodeSource(fullSource)
    }

    private fun decodeSource(source: PlanarYUVLuminanceSource): String? {
        // HybridBinarizer handles uneven lighting well; GlobalHistogramBinarizer is often
        // significantly more resilient against backlit LCD moire and sharp window borders.
        tryDecode(BinaryBitmap(HybridBinarizer(source)))?.let { return it }
        return tryDecode(BinaryBitmap(GlobalHistogramBinarizer(source)))
    }

    private fun tryDecode(bitmap: BinaryBitmap): String? =
        try {
            reader.decodeWithState(bitmap).text
        } catch (_: ReaderException) {
            null
        } finally {
            reader.reset()
        }

    companion object {
        private const val CENTER_CROP_RATIO = 0.78f
    }
}
