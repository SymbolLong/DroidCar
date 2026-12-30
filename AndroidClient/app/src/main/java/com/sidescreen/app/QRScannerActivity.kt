package com.sidescreen.app

import android.annotation.SuppressLint
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.util.Size
import android.view.MotionEvent
import android.view.WindowManager
import android.widget.Button
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Pure-offline QR scanner powered by CameraX + open-source ZXing core.
 * Zero Google Play Services, zero ML Kit, zero network/telemetry.
 */
class QRScannerActivity : AppCompatActivity() {
    private val analysisExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val frameDecoder = QrFrameDecoder()
    private var luminanceBuffer = ByteArray(0)
    private var rowBuffer = ByteArray(0)
    private var boundCamera: Camera? = null

    @Volatile
    private var alreadyDelivered = false
    private var lastInvalidToastMs = 0L

    private val periodicCenterFocus =
        object : Runnable {
            override fun run() {
                if (alreadyDelivered || isFinishing || isDestroyed) return
                val previewView = findViewById<PreviewView>(R.id.preview)
                if (previewView.width > 0 && previewView.height > 0) {
                    focusAt(previewView, previewView.width / 2f, previewView.height / 2f)
                }
                mainHandler.postDelayed(this, AUTO_FOCUS_INTERVAL_MS)
            }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_qr_scanner)
        enableFullscreenMode()
        findViewById<Button>(R.id.cancelButton).setOnClickListener { finishCanceled() }
        setupTapToFocus()
        startCamera()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) enableFullscreenMode()
    }

    private fun enableFullscreenMode() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.attributes.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            systemBarsBehavior =
                WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            hide(WindowInsetsCompat.Type.systemBars())
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun setupTapToFocus() {
        val previewView = findViewById<PreviewView>(R.id.preview)
        previewView.setOnTouchListener { _, event ->
            if (event.action == MotionEvent.ACTION_UP) {
                focusAt(previewView, event.x, event.y)
            }
            true
        }
    }

    private fun focusAt(
        previewView: PreviewView,
        x: Float,
        y: Float,
    ) {
        val camera = boundCamera ?: return
        val point = previewView.meteringPointFactory.createPoint(x, y)
        val action =
            FocusMeteringAction.Builder(point, FocusMeteringAction.FLAG_AF or FocusMeteringAction.FLAG_AE)
                .setAutoCancelDuration(3, TimeUnit.SECONDS)
                .build()
        camera.cameraControl.startFocusAndMetering(action)
    }

    override fun onDestroy() {
        mainHandler.removeCallbacks(periodicCenterFocus)
        boundCamera = null
        super.onDestroy()
        analysisExecutor.shutdown()
    }

    private fun startCamera() {
        val previewView = findViewById<PreviewView>(R.id.preview)
        val providerFuture = ProcessCameraProvider.getInstance(this)
        providerFuture.addListener({
            try {
                val provider = providerFuture.get()
                val preview =
                    Preview.Builder().build().also {
                        it.setSurfaceProvider(previewView.surfaceProvider)
                    }
                // Request >=720p analysis frames instead of CameraX's 640x480 default so
                // dense pairing QR codes keep enough pixels per module on tablet cameras.
                val resolutionSelector =
                    ResolutionSelector.Builder()
                        .setResolutionStrategy(
                            ResolutionStrategy(
                                PREFERRED_ANALYSIS_SIZE,
                                ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                            ),
                        )
                        .build()
                val analyzer =
                    ImageAnalysis.Builder()
                        .setResolutionSelector(resolutionSelector)
                        .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_YUV_420_888)
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                        .build()
                analyzer.setAnalyzer(analysisExecutor, this::analyze)
                provider.unbindAll()
                boundCamera =
                    provider.bindToLifecycle(
                        this,
                        CameraSelector.DEFAULT_BACK_CAMERA,
                        preview,
                        analyzer,
                    )
                mainHandler.removeCallbacks(periodicCenterFocus)
                mainHandler.postDelayed(periodicCenterFocus, INITIAL_FOCUS_DELAY_MS)
            } catch (e: Exception) {
                Log.e(TAG, "Camera bind failed", e)
                Toast.makeText(this, getString(R.string.qr_camera_unavailable), Toast.LENGTH_LONG).show()
                finishCanceled()
            }
        }, ContextCompat.getMainExecutor(this))
    }

    private fun analyze(proxy: ImageProxy) {
        if (alreadyDelivered) {
            proxy.close()
            return
        }
        try {
            val yPlane = proxy.planes.firstOrNull() ?: return
            val width = proxy.width
            val height = proxy.height
            val yBytes = extractLuminance(yPlane.buffer, width, height, yPlane.rowStride, yPlane.pixelStride)
            val raw = frameDecoder.decode(yBytes, width, height)

            if (raw != null && raw.startsWith("sidescreen://") && !alreadyDelivered) {
                val parsed = PairingURL.parse(raw)
                if (parsed == null) {
                    val now = System.currentTimeMillis()
                    if (now - lastInvalidToastMs > 2000L) {
                        lastInvalidToastMs = now
                        runOnUiThread {
                            Toast.makeText(this, getString(R.string.qr_invalid_code), Toast.LENGTH_SHORT).show()
                        }
                    }
                } else {
                    alreadyDelivered = true
                    mainHandler.removeCallbacks(periodicCenterFocus)
                    runOnUiThread {
                        setResult(RESULT_OK, Intent().putExtra(EXTRA_URL, raw))
                        finish()
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "ZXing scan error", e)
        } finally {
            proxy.close()
        }
    }

    private fun extractLuminance(
        buffer: java.nio.ByteBuffer,
        width: Int,
        height: Int,
        rowStride: Int,
        pixelStride: Int,
    ): ByteArray {
        val size = width * height
        if (luminanceBuffer.size != size) {
            luminanceBuffer = ByteArray(size)
        }
        val out = luminanceBuffer
        val duplicate = buffer.duplicate()
        duplicate.rewind()
        if (pixelStride == 1 && rowStride == width) {
            duplicate.get(out, 0, size)
            return out
        }
        if (rowBuffer.size < rowStride) {
            rowBuffer = ByteArray(rowStride)
        }
        val rowBuf = rowBuffer
        for (y in 0 until height) {
            val remaining = duplicate.remaining()
            if (remaining <= 0) break
            val toRead = minOf(rowStride, remaining)
            duplicate.get(rowBuf, 0, toRead)
            val rowOffset = y * width
            if (pixelStride == 1) {
                System.arraycopy(rowBuf, 0, out, rowOffset, minOf(width, toRead))
            } else {
                for (x in 0 until width) {
                    val srcIdx = x * pixelStride
                    if (srcIdx < toRead) {
                        out[rowOffset + x] = rowBuf[srcIdx]
                    }
                }
            }
        }
        return out
    }

    private fun finishCanceled() {
        setResult(RESULT_CANCELED)
        finish()
    }

    companion object {
        private const val TAG = "QRScanner"
        private const val INITIAL_FOCUS_DELAY_MS = 350L
        private const val AUTO_FOCUS_INTERVAL_MS = 2500L
        private val PREFERRED_ANALYSIS_SIZE = Size(1280, 720)
        const val EXTRA_URL = "qr_url"
    }
}
