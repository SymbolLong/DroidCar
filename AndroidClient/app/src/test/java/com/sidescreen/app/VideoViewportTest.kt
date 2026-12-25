package com.sidescreen.app

import org.junit.Assert.assertEquals
import org.junit.Test

class VideoViewportTest {
    @Test
    fun visibleRegionAccountsForMirroring() {
        viewport.begin(250f, 375f, 100f)
        viewport.move(250f, 375f, 200f, 1000, 500)
        assertEquals(ViewportRegion(0.125f, 0.375f, 0.5f), viewport.region(1000, 500, false, false))
        assertEquals(ViewportRegion(0.375f, 0.125f, 0.5f), viewport.region(1000, 500, true, true))
    }

    private val viewport = VideoViewport()

    @Test
    fun zoomKeepsDesktopPointUnderMovingFingers() {
        viewport.begin(600f, 800f, 200f)
        viewport.move(800f, 700f, 400f, 2400, 1080)
        assertEquals(2f, viewport.scale, 0f)
        assertEquals(0.25f, viewport.normalizedX(800f, 2400), 0.0001f)
        assertEquals(800f / 1080f, viewport.normalizedY(700f, 1080), 0.0001f)
    }

    @Test
    fun panAtMaximumZoomKeepsAllEdgesCovered() {
        viewport.begin(500f, 250f, 20f)
        viewport.move(500f, 250f, 200f, 1000, 500)
        assertEquals(4f, viewport.scale, 0f)
        repeat(5) {
            viewport.begin(900f, 450f, 100f)
            viewport.move(100f, 50f, 100f, 1000, 500)
        }
        assertEquals(1f, viewport.normalizedX(1000f, 1000), 0f)
        assertEquals(1f, viewport.normalizedY(500f, 500), 0f)
        repeat(5) {
            viewport.begin(100f, 50f, 100f)
            viewport.move(900f, 450f, 100f, 1000, 500)
        }
        assertEquals(0f, viewport.normalizedX(0f, 1000), 0f)
        assertEquals(0f, viewport.normalizedY(0f, 500), 0f)
    }

    @Test
    fun pinchInAndResetRestoreFullView() {
        viewport.begin(300f, 150f, 100f)
        viewport.move(300f, 150f, 250f, 1000, 500)
        viewport.move(500f, 300f, 20f, 1000, 500)
        assertEquals(1f, viewport.scale, 0f)
        assertEquals(0f, viewport.left, 0f)
        viewport.move(500f, 300f, 100f, 1000, 500)
        viewport.reset()
        assertEquals(1f, viewport.scale, 0f)
        assertEquals(0.5f, viewport.normalizedY(250f, 500), 0f)
    }

    @Test
    fun coincidentFingersCannotProduceInvalidTransform() {
        viewport.begin(0f, 0f, 0f)
        viewport.move(100f, 100f, 40f, 500, 1000)
        assertEquals(1f, viewport.scale, 0f)
        assertEquals(0f, viewport.top, 0f)
    }
}
