package com.arete.app.arete

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import android.widget.FrameLayout
import java.util.Locale
import java.util.concurrent.TimeUnit

class FocusShieldInterruptionActivity : Activity() {

    companion object {
        const val EXTRA_PACKAGE_NAME = "extra_package_name"
        const val EXTRA_SESSION_LABEL = "extra_session_label"
        const val EXTRA_END_TIME_MS = "extra_end_time_ms"
        const val EXTRA_STRICT_MODE = "extra_strict_mode"
        const val EXTRA_IS_SHORT_FORM = "extra_is_short_form"
    }

    private var targetEndTimeMs: Long = 0L
    private val handler = Handler(Looper.getMainLooper())
    private var customMediaRoot: CustomBlockingMediaManager.CustomMediaRootLayout? = null
    private lateinit var hudHandles: BlockingOverlayCardBuilder.HudHandles

    private val timerRunnable = object : Runnable {
        override fun run() {
            updateRemainingTime()
            handler.postDelayed(this, 1000)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }

        // Dedicated pure-dark canvas (#08090B) — intentionally not synced to app theme
        window.statusBarColor = BlockingOverlayCardBuilder.CANVAS_DARK
        window.navigationBarColor = BlockingOverlayCardBuilder.CANVAS_DARK

        val customRoot = CustomBlockingMediaManager.buildCustomBlockingRoot(this) {
            returnToArete()
        }
        val rootContainer: FrameLayout
        if (customRoot != null) {
            customMediaRoot = customRoot
            rootContainer = customRoot
        } else {
            rootContainer = FrameLayout(this).apply {
                setBackgroundColor(BlockingOverlayCardBuilder.CANVAS_DARK)
            }
        }

        hudHandles = BlockingOverlayCardBuilder.buildMinimalHud(this)
        BlockingOverlayCardBuilder.attachMinimalHudToStack(this, rootContainer, hudHandles.hudView)
        setContentView(rootContainer)

        initFromIntent(intent)
    }

    override fun onNewIntent(intent: Intent?) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent?.let { initFromIntent(it) }
    }

    private fun initFromIntent(intent: Intent) {
        targetEndTimeMs = intent.getLongExtra(EXTRA_END_TIME_MS, 0L)
        hudHandles.tvEyebrow.text = "FOCUS REMAINING"
        updateRemainingTime()
    }

    override fun onResume() {
        super.onResume()
        customMediaRoot?.resumePlayback()
        handler.removeCallbacks(timerRunnable)
        handler.post(timerRunnable)
    }

    override fun onPause() {
        super.onPause()
        customMediaRoot?.pausePlayback()
        handler.removeCallbacks(timerRunnable)
    }

    override fun onDestroy() {
        customMediaRoot?.releaseMedia()
        customMediaRoot = null
        super.onDestroy()
    }

    private fun updateRemainingTime() {
        if (!FocusShieldPreferences.isShieldActive(this)) {
            hudHandles.tvCountdown.text = "00:00"
            return
        }
        if (targetEndTimeMs <= 0L) {
            hudHandles.tvCountdown.text = "--:--"
            return
        }

        val remainingMs = targetEndTimeMs - System.currentTimeMillis()
        if (remainingMs <= 0) {
            hudHandles.tvCountdown.text = "00:00"
            finish()
            return
        }

        val minutes = TimeUnit.MILLISECONDS.toMinutes(remainingMs)
        val seconds = TimeUnit.MILLISECONDS.toSeconds(remainingMs) % 60
        hudHandles.tvCountdown.text = String.format(Locale.getDefault(), "%02d:%02d", minutes, seconds)
    }

    private fun returnToArete() {
        try {
            val launchIntent = packageManager.getLaunchIntentForPackage("com.arete.app.arete")
            if (launchIntent != null) {
                launchIntent.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                startActivity(launchIntent)
            } else {
                val homeIntent = Intent(Intent.ACTION_MAIN).apply {
                    addCategory(Intent.CATEGORY_HOME)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
                startActivity(homeIntent)
            }
        } catch (_: Exception) {}
        finish()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        returnToArete()
    }
}
