package com.sidescreen.app

import android.graphics.SurfaceTexture
import android.media.MediaFormat
import android.os.Handler
import android.os.Looper
import android.view.Surface
import android.view.TextureView
import android.view.View
import android.view.ViewGroup
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/** The full desktop keeps playing underneath, including during decoder startup. */
internal class ZoomOverlay {
    private val main = Handler(Looper.getMainLooper())
    private var active: Session? = null
    private var nextId = 0

    fun clear() {
        main.removeCallbacksAndMessages(null)
        val previous = active ?: return
        active = null
        previous.close()
    }

    fun schedule(
        touch: View,
        client: StreamClient,
        width: Int,
        height: Int,
        flipX: Boolean,
        flipY: Boolean,
        region: ViewportRegion,
    ) {
        clear()
        if (!client.zoomSupported || width <= 0 || height <= 0) return
        main.postDelayed({
            if (touch.isAttachedToWindow && client.zoomSupported) {
                val view = TextureView(touch.context)
                view.alpha = 0.001f
                view.scaleX = if (flipX) -1f else 1f
                view.scaleY = if (flipY) -1f else 1f
                val session = Session(++nextId, view, client, width, height, region)
                active = session
                view.surfaceTextureListener = session
                val parent = touch.parent as ViewGroup
                parent.addView(view, parent.indexOfChild(touch), ViewGroup.LayoutParams(-1, -1))
                session.armTimeout()
            }
        }, 150)
    }

    private inner class Session(
        val id: Int,
        val view: TextureView,
        val client: StreamClient,
        val width: Int,
        val height: Int,
        val region: ViewportRegion,
    ) : TextureView.SurfaceTextureListener {
        @Volatile private var closed = false
        private var decoder: VideoDecoder? = null
        private var surface: Surface? = null
        private val pending = AtomicInteger()
        private val timeout = Runnable { if (active === this) clear() }

        fun armTimeout() {
            main.removeCallbacks(timeout)
            main.postDelayed(timeout, 2200)
        }

        fun close() {
            closed = true
            client.onZoomFrame = null
            client.requestZoom(0)
            // Hide immediately but keep the SurfaceTexture attached until MediaCodec stops.
            view.alpha = 0f
            worker.execute {
                decoder?.release()
                surface?.release()
                view.post { (view.parent as? ViewGroup)?.removeView(view) }
            }
        }

        override fun onSurfaceTextureAvailable(
            texture: SurfaceTexture,
            w: Int,
            h: Int,
        ) {
            if (closed) return
            val display = view.display
            val output = Surface(texture)
            surface = output
            val mime = if (client.streamCodecIsHevc) MediaFormat.MIMETYPE_VIDEO_HEVC else MediaFormat.MIMETYPE_VIDEO_AVC
            worker.execute {
                if (closed) return@execute
                try {
                    decoder = VideoDecoder(output, display, width, height, mime)
                    decoder?.onKeyframeRequired = { _, _ -> main.post(timeout) }
                    main.post {
                        if (!closed) {
                            client.onZoomFrame = ::receive
                            client.requestZoom(id, region)
                        }
                    }
                } catch (e: Exception) {
                    DiagLog.log("Zoom", "Decoder unavailable: " + e.message)
                    main.post(timeout)
                }
            }
        }

        private fun receive(
            frameId: Int,
            data: ByteArray,
            size: Int,
            key: Boolean,
        ) {
            if (closed || frameId != id) {
                client.releaseBuffer(data)
                return
            }
            if (pending.incrementAndGet() > 3) {
                pending.decrementAndGet()
                client.releaseBuffer(data)
                main.post(timeout)
                return
            }
            val received = System.nanoTime()
            worker.execute {
                try {
                    if (!closed) decoder?.decode(data, size, received, key)
                } catch (e: IllegalStateException) {
                    main.post(timeout)
                } finally {
                    pending.decrementAndGet()
                    client.releaseBuffer(data)
                }
            }
        }

        override fun onSurfaceTextureUpdated(texture: SurfaceTexture) {
            if (closed) return
            if (view.alpha < 1f) {
                view.alpha = 1f
                DiagLog.log("Zoom", "Detail visible " + id)
            }
            armTimeout()
        }

        override fun onSurfaceTextureSizeChanged(
            texture: SurfaceTexture,
            w: Int,
            h: Int,
        ) = Unit

        override fun onSurfaceTextureDestroyed(texture: SurfaceTexture): Boolean {
            if (!closed && active === this) clear()
            worker.execute { texture.release() }
            return false
        }
    }

    companion object {
        private val worker = Executors.newSingleThreadExecutor()
    }
}
