package com.arete.app.arete

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.content.res.ResourcesCompat
import kotlin.math.roundToInt

/**
 * Minimal full-screen-Stack bottom HUD for Areté's App Blocking screen.
 * Dedicated pure-dark aesthetic (#08090B canvas, #141619 HUD) — NO dynamic theme sync.
 * Renders ONLY the user's custom motivational text (above or below) and the Focus Remaining timer.
 */
object BlockingOverlayCardBuilder {

    const val CANVAS_DARK = 0xFF08090B.toInt()
    private const val CARD_RGB_R = 0x14
    private const val CARD_RGB_G = 0x16
    private const val CARD_RGB_B = 0x19
    private const val EYEBROW_MUTED = 0xFF9CA3AF.toInt()
    private const val TEXT_BRIGHT = 0xFFF7F7F5.toInt()
    private const val DROP_SHADOW_BLACK_75 = 0xBF000000.toInt()

    private const val PREFS_NAME = "arete_blocking_card_prefs"
    private const val KEY_BLOCK_CARD_OPACITY = "block_card_opacity"
    private const val KEY_CUSTOM_TEXT = "block_custom_text"
    private const val KEY_TEXT_POSITION = "block_text_position"
    private const val KEY_TEXT_SIZE_SP = "block_text_size_sp"

    const val DEFAULT_CUSTOM_TEXT = "Lock in. Future you is watching."

    data class BlockHudConfig(
        val opacity: Float,
        val customText: String,
        val textPosition: String, // "above" | "below"
        val textSizeSp: Float
    )

    data class HudHandles(
        val hudView: View,
        val tvCustomText: TextView,
        val tvEyebrow: TextView,
        val tvCountdown: TextView
    )

    fun saveBlockHudConfig(
        context: Context,
        opacity: Float,
        customText: String,
        textPosition: String,
        textSizeSp: Float
    ) {
        val clampedOpacity = opacity.coerceIn(0.0f, 1.0f)
        val normalizedPos = if (textPosition == "below") "below" else "above"
        val clampedSize = textSizeSp.coerceIn(12.0f, 28.0f)
        context.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putFloat(KEY_BLOCK_CARD_OPACITY, clampedOpacity)
            .putString(KEY_CUSTOM_TEXT, customText)
            .putString(KEY_TEXT_POSITION, normalizedPos)
            .putFloat(KEY_TEXT_SIZE_SP, clampedSize)
            .apply()
    }

    fun loadBlockHudConfig(context: Context): BlockHudConfig {
        val prefs = context.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val opacity = prefs.getFloat(KEY_BLOCK_CARD_OPACITY, 0.35f).coerceIn(0.0f, 1.0f)
        val customText = prefs.getString(KEY_CUSTOM_TEXT, DEFAULT_CUSTOM_TEXT) ?: DEFAULT_CUSTOM_TEXT
        val pos = if (prefs.getString(KEY_TEXT_POSITION, "above") == "below") "below" else "above"
        val sizeSp = prefs.getFloat(KEY_TEXT_SIZE_SP, 16.0f).coerceIn(12.0f, 28.0f)
        return BlockHudConfig(
            opacity = opacity,
            customText = customText,
            textPosition = pos,
            textSizeSp = sizeSp
        )
    }

    fun buildMinimalHud(context: Context): HudHandles {
        val config = loadBlockHudConfig(context)
        val barlowBold = loadFont(context, R.font.barlow_condensed_bold, "sans-serif-condensed", Typeface.BOLD)
        val jakartaMedium = loadFont(context, R.font.plus_jakarta_sans_medium, "sans-serif-medium", Typeface.NORMAL)
        val jakartaSemiBold = loadFont(context, R.font.plus_jakarta_sans_semibold, "sans-serif-medium", Typeface.BOLD)

        val padH = dp(context, 20f)
        val padV = dp(context, 14f)

        val hud = MinimalHudContainer(context, config.opacity).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(padH, padV, padH, padV)
        }

        // 1. User's Custom Motivational Text
        val trimmedQuote = config.customText.trim()
        val customTextTv = TextView(context).apply {
            text = trimmedQuote
            setTextColor(TEXT_BRIGHT)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, config.textSizeSp)
            typeface = jakartaSemiBold
            gravity = Gravity.CENTER
            includeFontPadding = false
            setLineSpacing(dp(context, 2f).toFloat(), 1.0f)
            setShadowLayer(8f, 0f, 1.5f, DROP_SHADOW_BLACK_75)
            visibility = if (trimmedQuote.isEmpty()) View.GONE else View.VISIBLE
        }

        // 2. Focus Remaining Timer Block (micro-eyebrow + 34sp Barlow Condensed Bold)
        val timerBlock = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
        }

        val eyebrowTv = TextView(context).apply {
            text = "FOCUS REMAINING"
            setTextColor(EYEBROW_MUTED)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
            typeface = jakartaMedium
            isAllCaps = true
            letterSpacing = 0.13f
            includeFontPadding = false
            gravity = Gravity.CENTER
            setShadowLayer(8f, 0f, 1.5f, DROP_SHADOW_BLACK_75)
        }
        timerBlock.addView(eyebrowTv)

        val countdownTv = TextView(context).apply {
            id = R.id.tvTimerCountdown
            text = "00:00"
            setTextColor(TEXT_BRIGHT)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 34f)
            typeface = barlowBold
            fontFeatureSettings = "tnum"
            includeFontPadding = false
            gravity = Gravity.CENTER
            letterSpacing = 0.02f
            setShadowLayer(8f, 0f, 1.5f, DROP_SHADOW_BLACK_75)
        }
        timerBlock.addView(
            countdownTv,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(context, 2f)
            }
        )

        // Assemble in chosen order: "above" (default) or "below"
        if (config.textPosition == "below") {
            hud.addView(timerBlock)
            if (trimmedQuote.isNotEmpty()) {
                hud.addView(
                    customTextTv,
                    LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.WRAP_CONTENT,
                        LinearLayout.LayoutParams.WRAP_CONTENT
                    ).apply {
                        topMargin = dp(context, 10f)
                    }
                )
            }
        } else {
            if (trimmedQuote.isNotEmpty()) {
                hud.addView(
                    customTextTv,
                    LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.WRAP_CONTENT,
                        LinearLayout.LayoutParams.WRAP_CONTENT
                    ).apply {
                        bottomMargin = dp(context, 10f)
                    }
                )
            }
            hud.addView(timerBlock)
        }

        return HudHandles(
            hudView = hud,
            tvCustomText = customTextTv,
            tvEyebrow = eyebrowTv,
            tvCountdown = countdownTv
        )
    }

    fun attachMinimalHudToStack(context: Context, root: FrameLayout, hudView: View) {
        val marginH = dp(context, 24f)
        root.addView(
            hudView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            ).apply {
                marginStart = marginH
                marginEnd = marginH
                bottomMargin = dp(context, 36f)
            }
        )
    }

    private fun loadFont(context: Context, resId: Int, fallbackFamily: String, style: Int): Typeface {
        return try {
            ResourcesCompat.getFont(context, resId) ?: Typeface.create(fallbackFamily, style)
        } catch (_: Exception) {
            Typeface.create(fallbackFamily, style)
        }
    }

    private fun dp(context: Context, value: Float): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value,
            context.resources.displayMetrics
        ).roundToInt()

    /**
     * Compact dark HUD container (#141619 @ custom opacity, 20dp radius) with proportional 1px border
     * that disappears completely at 0% opacity.
     */
    private class MinimalHudContainer(
        context: Context,
        opacity: Float
    ) : LinearLayout(context) {

        private val clampedOpacity = opacity.coerceIn(0.0f, 1.0f)
        private val radiusPx = dp(context, 20f).toFloat()
        private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            val alpha = (clampedOpacity * 255f).roundToInt().coerceIn(0, 255)
            color = Color.argb(alpha, CARD_RGB_R, CARD_RGB_G, CARD_RGB_B)
        }
        private val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1f
            val borderAlpha = (26f * clampedOpacity).roundToInt().coerceIn(0, 26)
            color = Color.argb(borderAlpha, 255, 255, 255)
        }
        private val rect = RectF()

        init {
            setWillNotDraw(false)
            elevation = if (clampedOpacity > 0.02f) dp(context, 10f * clampedOpacity).toFloat() else 0f
        }

        override fun onDraw(canvas: Canvas) {
            val w = width.toFloat()
            val h = height.toFloat()
            if (w > 0f && h > 0f && clampedOpacity > 0.005f) {
                rect.set(0.5f, 0.5f, w - 0.5f, h - 0.5f)
                canvas.drawRoundRect(rect, radiusPx, radiusPx, fillPaint)
                canvas.drawRoundRect(rect, radiusPx, radiusPx, borderPaint)
            }
            super.onDraw(canvas)
        }
    }
}
