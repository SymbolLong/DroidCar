package com.sidescreen.app

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.WindowManager
import android.widget.Button
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.MultiFormatReader
import com.google.zxing.NotFoundException
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.common.HybridBinarizer
import java.util.EnumMap
import java.util.concurrent.Executors

/**
 * Pure-offline QR scanner powered by CameraX + open-source ZXing core.
 * Zero Google Play Services, zero ML Kit, zero network/telemetry.
 */
class QRScannerActivity : AppCompatActivity() {
    private val analysisExecutor = Executors.newSingleThreadExecutor()
    private val reader =
        MultiFormatReader().apply {
            val hints = EnumMap<DecodeHintType, Any>(DecodeHintType::class.java)
            hints[DecodeHintType.POSSIBLE_FORMATS] = listOf(BarcodeFormat.QR_CODE)
            hints[DecodeHintType.TRY_HARDER] = true
            setHints(hints)
        }

    @Volatile
    private var alreadyDelivered = false
    private var lastInvalidToastMs = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_qr_scanner)
        enableFullscreenMode()
        findViewById<Button>(R.id.cancelButton).setOnClickListener { finishCanceled() }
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

    override fun onDestroy() {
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
                val analyzer =
                    ImageAnalysis.Builder()
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                        .build()
                analyzer.setAnalyzer(analysisExecutor, this::analyze)
                provider.unbindAll()
                provider.bindToLifecycle(this, CameraSelector.DEFAULT_BACK_CAMERA, preview, analyzer)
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
            val source = PlanarYUVLuminanceSource(yBytes, width, height, 0, 0, width, height, false)
            val bitmap = BinaryBitmap(HybridBinarizer(source))
            val raw =
                try {
                    reader.decodeWithState(bitmap).text
                } catch (_: NotFoundException) {
                    null
                } finally {
                    reader.reset()
                }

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
        val out = ByteArray(width * height)
        val duplicate = buffer.duplicate()
        duplicate.rewind()
        if (pixelStride == 1 && rowStride == width) {
            duplicate.get(out, 0, out.size)
            return out
        }
        val rowBuf = ByteArray(rowStride)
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
        const val EXTRA_URL = "qr_url"
    }
}
