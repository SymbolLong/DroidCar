package com.sidescreen.app

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.SweepGradient
import android.util.AttributeSet
import android.view.View

/**
 * Seamless 3-color sweep-gradient circular ring used around the top-right "?"
 * usage-guide button. Rotated smoothly via hardware-accelerated View.ROTATION.
 */
class TricolorRingView
    @JvmOverloads
    constructor(
        context: Context,
        attrs: AttributeSet? = null,
        defStyleAttr: Int = 0,
    ) : View(context, attrs, defStyleAttr) {
        private val strokeWidthPx = 2.2f * resources.displayMetrics.density
        private val ringPaint =
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = strokeWidthPx
                strokeCap = Paint.Cap.ROUND
            }

        // Cyan -> Indigo-Violet -> Emerald -> back to Cyan (seamless 360° loop)
        private val colors =
            intArrayOf(
                Color.parseColor("#38BDF8"),
                Color.parseColor("#818CF8"),
                Color.parseColor("#4ADE80"),
                Color.parseColor("#38BDF8"),
            )
        private val positions = floatArrayOf(0f, 0.34f, 0.67f, 1f)

        override fun onSizeChanged(
            w: Int,
            h: Int,
            oldw: Int,
            oldh: Int,
        ) {
            super.onSizeChanged(w, h, oldw, oldh)
            if (w > 0 && h > 0) {
                ringPaint.shader = SweepGradient(w / 2f, h / 2f, colors, positions)
            }
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val cx = width / 2f
            val cy = height / 2f
            val radius = (minOf(width, height) - strokeWidthPx) / 2f
            if (radius > 0f) {
                canvas.drawCircle(cx, cy, radius, ringPaint)
            }
        }
    }
