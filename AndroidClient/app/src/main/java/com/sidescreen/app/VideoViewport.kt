package com.sidescreen.app

internal data class ViewportRegion(val x: Float, val y: Float, val span: Float)

/** Pixel coordinates relative to the unscaled, full-screen touch layer. */
internal class VideoViewport {
    var scale = 1f
        private set
    var left = 0f
        private set
    var top = 0f
        private set

    private var focusX = 0f
    private var focusY = 0f
    private var span = 0f

    fun region(
        width: Int,
        height: Int,
        flipX: Boolean,
        flipY: Boolean,
    ): ViewportRegion {
        val extent = 1f / scale
        val limit = 1f - extent

        fun origin(
            value: Float,
            flip: Boolean,
        ) = (if (flip) limit - value else value).coerceIn(0f, limit)
        return ViewportRegion(origin(normalizedX(0f, width), flipX), origin(normalizedY(0f, height), flipY), extent)
    }

    fun reset() {
        scale = 1f
        left = 0f
        top = 0f
        span = 0f
    }

    fun begin(
        x: Float,
        y: Float,
        distance: Float,
    ) {
        focusX = x
        focusY = y
        span = distance
    }

    fun move(
        x: Float,
        y: Float,
        distance: Float,
        width: Int,
        height: Int,
    ) {
        // Keep the same desktop point under the moving midpoint, even at the zoom limit.
        val next = if (span > 0f) (scale * distance / span).coerceIn(1f, 4f) else scale
        val ratio = next / scale
        left = (x - (focusX - left) * ratio).coerceIn(width * (1f - next), 0f)
        top = (y - (focusY - top) * ratio).coerceIn(height * (1f - next), 0f)
        scale = next
        begin(x, y, distance)
    }

    fun normalizedX(
        x: Float,
        width: Int,
    ): Float = ((x - left) / (width * scale)).coerceIn(0f, 1f)

    fun normalizedY(
        y: Float,
        height: Int,
    ): Float = ((y - top) / (height * scale)).coerceIn(0f, 1f)
}
