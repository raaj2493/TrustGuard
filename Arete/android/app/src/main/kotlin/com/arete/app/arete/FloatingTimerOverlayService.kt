package com.arete.app.arete

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Outline
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewOutlineProvider
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.view.animation.OvershootInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import androidx.core.content.res.ResourcesCompat
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.roundToInt

/**
 * Theme-Synced Circular Floating Focus Overlay with Clean Tap-to-Expand Control Card.
 *
 * 1. Default Collapsed State: 54dp × 54dp Circular Badge
 *    - Active theme's surfaceCard fill with subtle ambient shadow.
 *    - Crisp 3.5dp outer circular progress ring in primaryAccent over 20% opacity track.
 *    - Centered Barlow Condensed Bold 16sp tabular minutes ("13m" / "45s") in textPrimary.
 * 2. Tap-to-Expand State: Clean 196dp × 68dp Compact Card (18dp radius)
 *    - Active theme's surfaceCard with 1dp primaryAccent@25% border & soft elevation.
 *    - Left: 22dp progress ring + MM:SS (Barlow Condensed Bold 18sp) over FOCUS ACTIVE label.
 *    - Right: Two circular action buttons (primaryContainer fill + primaryAccent icon):
 *      Pause/Resume and Open Areté.
 *    - Collapses smoothly (200ms) back to 54dp circle on outside tap, card tap, or 4s idle.
 */
class FloatingTimerOverlayService : Service() {

    enum class OverlayState {
        CIRCULAR_BADGE,
        EXPANDED_CARD
    }

    data class OverlayThemeTokens(
        val backgroundCanvas: Int,
        val surfaceCard: Int,
        val surfaceSubtle: Int,
        val primaryAccent: Int,
        val primaryContainer: Int,
        val textPrimary: Int,
        val textSecondary: Int,
        val hairlineDivider: Int,
        val overlayOpacity: Float,
        val isDark: Boolean
    )

    companion object {
        const val ACTION_SHOW = "com.arete.app.FLOATING_TIMER_SHOW"
        const val ACTION_HIDE = "com.arete.app.FLOATING_TIMER_HIDE"
        const val ACTION_UPDATE = "com.arete.app.FLOATING_TIMER_UPDATE"
        const val ACTION_THEME_UPDATE = "com.arete.app.FLOATING_TIMER_THEME_UPDATE"
        const val ACTION_PAYMENT_SUPPRESS = "com.arete.app.FLOATING_TIMER_PAYMENT_SUPPRESS"
        const val ACTION_PAYMENT_RESTORE = "com.arete.app.FLOATING_TIMER_PAYMENT_RESTORE"

        const val EXTRA_REMAINING_SECONDS = "extra_remaining_seconds"
        const val EXTRA_TOTAL_SECONDS = "extra_total_seconds"
        const val EXTRA_IS_RUNNING = "extra_is_running"
        const val EXTRA_IS_BREAK = "extra_is_break"

        private const val PREFS_NAME = "arete_overlay_theme_prefs"
        private const val KEY_BACKGROUND_CANVAS = "overlay_background_canvas"
        private const val KEY_SURFACE_CARD = "overlay_surface_card"
        private const val KEY_SURFACE_SUBTLE = "overlay_surface_subtle"
        private const val KEY_PRIMARY_ACCENT = "overlay_primary_accent"
        private const val KEY_PRIMARY_CONTAINER = "overlay_primary_container"
        private const val KEY_TEXT_PRIMARY = "overlay_text_primary"
        private const val KEY_TEXT_SECONDARY = "overlay_text_secondary"
        private const val KEY_HAIRLINE_DIVIDER = "overlay_hairline_divider"
        private const val KEY_OPACITY = "overlay_opacity"
        private const val KEY_IS_DARK = "overlay_is_dark"

        private const val NOTIFICATION_ID = 9015
        private const val CHANNEL_ID = "arete_floating_overlay_channel"
        private const val AUTO_COLLAPSE_DELAY_MS = 4000L

        var isOverlayShowing: Boolean = false
            private set

        @Volatile
        var isSuppressedForPayment: Boolean = false
            private set

        private fun parseHexColor(hex: String?, fallback: Int): Int {
            if (hex.isNullOrBlank()) return fallback
            return try {
                Color.parseColor(hex)
            } catch (_: Exception) {
                fallback
            }
        }

        fun loadThemeTokens(context: Context): OverlayThemeTokens {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val isDark = prefs.getBoolean(KEY_IS_DARK, false)
            val defaultBg = if (isDark) Color.parseColor("#111214") else Color.parseColor("#F7F7F5")
            val defaultSurface = if (isDark) Color.parseColor("#1A1C1E") else Color.parseColor("#FFFFFF")
            val defaultSubtle = if (isDark) Color.parseColor("#24272A") else Color.parseColor("#EFEFE9")
            val defaultAccent = if (isDark) Color.parseColor("#52B788") else Color.parseColor("#1F4E3D")
            val defaultContainer = if (isDark) Color.parseColor("#1D352B") else Color.parseColor("#E4EDE8")
            val defaultText = if (isDark) Color.parseColor("#F2F4F3") else Color.parseColor("#161817")
            val defaultSecondary = if (isDark) Color.parseColor("#8E9490") else Color.parseColor("#6B706C")
            val defaultDivider = if (isDark) Color.parseColor("#2E3336") else Color.parseColor("#EAEAE4")

            return OverlayThemeTokens(
                backgroundCanvas = parseHexColor(prefs.getString(KEY_BACKGROUND_CANVAS, null), defaultBg),
                surfaceCard = parseHexColor(prefs.getString(KEY_SURFACE_CARD, null), defaultSurface),
                surfaceSubtle = parseHexColor(prefs.getString(KEY_SURFACE_SUBTLE, null), defaultSubtle),
                primaryAccent = parseHexColor(prefs.getString(KEY_PRIMARY_ACCENT, null), defaultAccent),
                primaryContainer = parseHexColor(prefs.getString(KEY_PRIMARY_CONTAINER, null), defaultContainer),
                textPrimary = parseHexColor(prefs.getString(KEY_TEXT_PRIMARY, null), defaultText),
                textSecondary = parseHexColor(prefs.getString(KEY_TEXT_SECONDARY, null), defaultSecondary),
                hairlineDivider = parseHexColor(prefs.getString(KEY_HAIRLINE_DIVIDER, null), defaultDivider),
                overlayOpacity = prefs.getFloat(KEY_OPACITY, 1.0f).coerceIn(0.40f, 1.0f),
                isDark = isDark
            )
        }

        fun saveAndApplyTheme(
            context: Context,
            backgroundCanvas: String,
            surfaceCard: String,
            surfaceSubtle: String,
            primaryAccent: String,
            primaryContainer: String,
            textPrimary: String,
            textSecondary: String,
            hairlineDivider: String,
            overlayOpacity: Double,
            isDark: Boolean
        ) {
            val clamped = overlayOpacity.toFloat().coerceIn(0.40f, 1.0f)
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_BACKGROUND_CANVAS, backgroundCanvas)
                .putString(KEY_SURFACE_CARD, surfaceCard)
                .putString(KEY_SURFACE_SUBTLE, surfaceSubtle)
                .putString(KEY_PRIMARY_ACCENT, primaryAccent)
                .putString(KEY_PRIMARY_CONTAINER, primaryContainer)
                .putString(KEY_TEXT_PRIMARY, textPrimary)
                .putString(KEY_TEXT_SECONDARY, textSecondary)
                .putString(KEY_HAIRLINE_DIVIDER, hairlineDivider)
                .putFloat(KEY_OPACITY, clamped)
                .putBoolean(KEY_IS_DARK, isDark)
                .apply()

            if (isOverlayShowing) {
                val intent = Intent(context, FloatingTimerOverlayService::class.java).apply {
                    action = ACTION_THEME_UPDATE
                }
                try {
                    context.startService(intent)
                } catch (_: Exception) {}
            }
        }

        fun show(
            context: Context,
            remainingSeconds: Int,
            totalSeconds: Int,
            isRunning: Boolean,
            isBreak: Boolean
        ) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(context)) {
                return
            }
            val intent = Intent(context, FloatingTimerOverlayService::class.java).apply {
                action = ACTION_SHOW
                putExtra(EXTRA_REMAINING_SECONDS, remainingSeconds)
                putExtra(EXTRA_TOTAL_SECONDS, totalSeconds)
                putExtra(EXTRA_IS_RUNNING, isRunning)
                putExtra(EXTRA_IS_BREAK, isBreak)
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (_: Exception) {}
        }

        fun update(
            context: Context,
            remainingSeconds: Int,
            totalSeconds: Int,
            isRunning: Boolean,
            isBreak: Boolean
        ) {
            if (!isOverlayShowing) return
            val intent = Intent(context, FloatingTimerOverlayService::class.java).apply {
                action = ACTION_UPDATE
                putExtra(EXTRA_REMAINING_SECONDS, remainingSeconds)
                putExtra(EXTRA_TOTAL_SECONDS, totalSeconds)
                putExtra(EXTRA_IS_RUNNING, isRunning)
                putExtra(EXTRA_IS_BREAK, isBreak)
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {}
        }

        fun hide(context: Context) {
            isSuppressedForPayment = false
            if (!isOverlayShowing) return
            val intent = Intent(context, FloatingTimerOverlayService::class.java).apply {
                action = ACTION_HIDE
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {}
        }

        fun suppressForPayment(context: Context) {
            if (!isOverlayShowing) return
            isSuppressedForPayment = true
            val intent = Intent(context, FloatingTimerOverlayService::class.java).apply {
                action = ACTION_PAYMENT_SUPPRESS
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {}
        }

        fun restoreAfterPayment(context: Context) {
            if (!isSuppressedForPayment || MainActivity.isMainActivityForeground) return
            if (PaymentSafetyHelper.isInPaymentCooldown()) return
            isSuppressedForPayment = false
            val intent = Intent(context, FloatingTimerOverlayService::class.java).apply {
                action = ACTION_PAYMENT_RESTORE
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {}
        }
    }

    private var windowManager: WindowManager? = null
    private var rootView: FrameLayout? = null
    private var windowLayoutParams: WindowManager.LayoutParams? = null

    // Stage 1: 54dp × 54dp Theme-Synced Circular Badge
    private var circleBadgeView: CircularBadgeView? = null

    // Stage 2: Clean 196dp × 68dp Compact Expanded Card (no opacity controls)
    private var expandedCardContainer: LinearLayout? = null
    private var expandedRingView: CompactProgressRingView? = null
    private var expandedTimerText: TextView? = null
    private var expandedStatusBadge: TextView? = null
    private var expandedPlayBtn: FrameLayout? = null
    private var expandedPlayIcon: ImageView? = null
    private var expandedOpenBtn: FrameLayout? = null
    private var expandedOpenIcon: ImageView? = null

    // Native Dismiss Target ("✕" at bottom-center)
    private var dismissTargetView: FrameLayout? = null
    private var dismissCrossView: DismissCrossTargetView? = null
    private var dismissParams: WindowManager.LayoutParams? = null
    private var isHoveringDismiss: Boolean = false
    private var isDismissShowing: Boolean = false

    private var currentState: OverlayState = OverlayState.CIRCULAR_BADGE
    private var isTransitioning: Boolean = false
    private var lastBadgeTapTime: Long = 0L

    private var barlowBoldTypeface: Typeface? = null
    private lateinit var themeTokens: OverlayThemeTokens

    private val uiHandler = Handler(Looper.getMainLooper())
    private val collapseRunnable = Runnable {
        if (currentState == OverlayState.EXPANDED_CARD) {
            transitionToState(OverlayState.CIRCULAR_BADGE, animate = true)
        }
    }

    private var remainingSeconds: Int = 25 * 60
    private var totalSeconds: Int = 25 * 60
    private var isRunning: Boolean = true
    private var isBreak: Boolean = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        themeTokens = loadThemeTokens(this)
        barlowBoldTypeface = try {
            ResourcesCompat.getFont(this, R.font.barlow_condensed_bold)
        } catch (_: Exception) {
            try {
                ResourcesCompat.getFont(this, R.font.barlow_condensed_semibold)
            } catch (_: Exception) {
                Typeface.create("sans-serif-condensed", Typeface.BOLD)
            }
        }
        startServiceForeground()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) return START_NOT_STICKY

        when (intent.action) {
            ACTION_SHOW -> {
                isSuppressedForPayment = false
                themeTokens = loadThemeTokens(this)
                remainingSeconds = intent.getIntExtra(EXTRA_REMAINING_SECONDS, remainingSeconds)
                totalSeconds = intent.getIntExtra(EXTRA_TOTAL_SECONDS, totalSeconds)
                isRunning = intent.getBooleanExtra(EXTRA_IS_RUNNING, true)
                isBreak = intent.getBooleanExtra(EXTRA_IS_BREAK, false)
                currentState = OverlayState.CIRCULAR_BADGE
                if (!PaymentSafetyHelper.isInPaymentCooldown()) {
                    createOrUpdateOverlay()
                } else {
                    isSuppressedForPayment = true
                }
            }
            ACTION_UPDATE -> {
                remainingSeconds = intent.getIntExtra(EXTRA_REMAINING_SECONDS, remainingSeconds)
                val newTotal = intent.getIntExtra(EXTRA_TOTAL_SECONDS, 0)
                if (newTotal > 0) totalSeconds = newTotal
                isRunning = intent.getBooleanExtra(EXTRA_IS_RUNNING, isRunning)
                isBreak = intent.getBooleanExtra(EXTRA_IS_BREAK, isBreak)
                if (!isSuppressedForPayment) {
                    updateUiState()
                }
            }
            ACTION_THEME_UPDATE -> {
                themeTokens = loadThemeTokens(this)
                if (!isSuppressedForPayment && rootView != null) {
                    updateUiState()
                }
            }
            ACTION_PAYMENT_SUPPRESS -> {
                cancelAutoCollapseTimer()
                removeOverlayView()
            }
            ACTION_PAYMENT_RESTORE -> {
                if (!isSuppressedForPayment && FocusShieldPreferences.isShieldActive(this) && !MainActivity.isMainActivityForeground) {
                    themeTokens = loadThemeTokens(this)
                    currentState = OverlayState.CIRCULAR_BADGE
                    createOrUpdateOverlay()
                }
            }
            ACTION_HIDE -> {
                isSuppressedForPayment = false
                cancelAutoCollapseTimer()
                removeOverlayView()
                stopForeground(true)
                stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    private fun startServiceForeground() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Areté Floating Pill Service",
                NotificationManager.IMPORTANCE_MIN
            ).apply {
                description = "Background floating timer overlay"
                setShowBadge(false)
            }
            notificationManager.createNotificationChannel(channel)
        }

        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val pendingIntent = if (launchIntent != null) {
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            PendingIntent.getActivity(this, 9020, launchIntent, flags)
        } else null

        val notification: Notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_arete)
            .setContentTitle("Areté Focus Session Active")
            .setContentText("Floating overlay is active. Tap to return.")
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setOngoing(true)
            .setContentIntent(pendingIntent)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun dpToPx(dp: Float): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            dp,
            resources.displayMetrics
        ).roundToInt()
    }

    private fun spToPx(sp: Float): Float {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_SP,
            sp,
            resources.displayMetrics
        )
    }

    private fun withAlpha(color: Int, alphaFraction: Float): Int {
        val alpha = (alphaFraction.coerceIn(0f, 1f) * 255f).roundToInt().coerceIn(0, 255)
        return Color.argb(alpha, Color.red(color), Color.green(color), Color.blue(color))
    }

    private fun formatPillTime(seconds: Int): String {
        val safeSeconds = seconds.coerceAtLeast(0)
        val mins = safeSeconds / 60
        val secs = safeSeconds % 60
        return String.format("%02d:%02d", mins, secs)
    }

    private fun formatBadgeTime(seconds: Int): String {
        val safeSeconds = seconds.coerceAtLeast(0)
        return if (safeSeconds < 60) {
            "${safeSeconds}s"
        } else {
            "${safeSeconds / 60}m"
        }
    }

    private fun triggerHaptic() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                vibrator?.vibrate(VibrationEffect.createOneShot(18, VibrationEffect.DEFAULT_AMPLITUDE))
            } else {
                rootView?.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
            }
        } catch (_: Exception) {}
    }

    private fun createOrUpdateOverlay() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            stopSelf()
            return
        }

        if (rootView != null) {
            cancelAutoCollapseTimer()
            transitionToState(OverlayState.CIRCULAR_BADGE, animate = false)
            updateUiState()
            return
        }

        val displayMetrics = resources.displayMetrics
        val screenWidth = displayMetrics.widthPixels
        val screenHeight = displayMetrics.heightPixels
        val badgeSize = dpToPx(54f)
        val margin = dpToPx(12f)

        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        // FLAG_NOT_FOCUSABLE ensures typing in underlying apps is never interrupted;
        // FLAG_WATCH_OUTSIDE_TOUCH lets tapping outside the expanded card collapse it cleanly.
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = screenWidth - badgeSize - margin
            y = screenHeight / 4
        }
        windowLayoutParams = params

        val root = object : FrameLayout(this) {
            override fun onTouchEvent(event: MotionEvent): Boolean {
                if (event.action == MotionEvent.ACTION_OUTSIDE &&
                    currentState == OverlayState.EXPANDED_CARD
                ) {
                    transitionToState(OverlayState.CIRCULAR_BADGE, animate = true)
                    return true
                }
                return super.onTouchEvent(event)
            }
        }.apply {
            setBackgroundColor(Color.TRANSPARENT)
            setPadding(0, 0, 0, 0)
            clipChildren = false
            clipToPadding = false
        }
        rootView = root

        // 1. Default Collapsed State: 54dp × 54dp Circular Badge
        val badge = CircularBadgeView(this).apply {
            layoutParams = FrameLayout.LayoutParams(badgeSize, badgeSize, Gravity.START or Gravity.TOP)
            visibility = View.VISIBLE
        }
        circleBadgeView = badge
        root.addView(badge)

        // 2. Tap-to-Expand State: Clean 196dp × 68dp Compact Card (zero opacity controls)
        val expandedCard = buildExpandedCardView()
        expandedCardContainer = expandedCard
        root.addView(expandedCard)

        // 3. Bottom-Center Native Dismiss Target ("✕")
        setupDismissTarget(layoutType)

        // 4. Drag-and-Snap & Tap Interactions
        setupBadgeInteractions(badge, params)
        setupExpandedCardInteractions(expandedCard, params)

        updateUiState()

        try {
            windowManager?.addView(root, params)
            isOverlayShowing = true
        } catch (_: Exception) {
            isOverlayShowing = false
            stopSelf()
        }
    }

    private fun buildExpandedCardView(): LinearLayout {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dpToPx(12f), dpToPx(10f), dpToPx(10f), dpToPx(10f))
            elevation = dpToPx(10f).toFloat()
            layoutParams = FrameLayout.LayoutParams(
                dpToPx(196f),
                dpToPx(68f),
                Gravity.START or Gravity.TOP
            )
            visibility = View.GONE
        }

        // Left: 22dp circular progress indicator
        val ring = CompactProgressRingView(this, ringSizeDp = 22f, strokeWidthDp = 2.5f).apply {
            layoutParams = LinearLayout.LayoutParams(dpToPx(22f), dpToPx(22f)).apply {
                marginEnd = dpToPx(8f)
            }
        }
        expandedRingView = ring
        card.addView(ring)

        // Center-Left: Live MM:SS (18sp Barlow Condensed Bold) stacked over FOCUS ACTIVE
        val timeCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }

        val timerTv = TextView(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            typeface = barlowBoldTypeface ?: Typeface.create("sans-serif-condensed", Typeface.BOLD)
            fontFeatureSettings = "tnum"
            includeFontPadding = false
            maxLines = 1
            letterSpacing = 0.02f
        }
        expandedTimerText = timerTv
        timeCol.addView(timerTv)

        val badgeTv = TextView(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 8.5f)
            typeface = Typeface.create("sans-serif", Typeface.BOLD)
            includeFontPadding = false
            maxLines = 1
            letterSpacing = 0.07f
            setPadding(0, dpToPx(2f), 0, 0)
        }
        expandedStatusBadge = badgeTv
        timeCol.addView(badgeTv)

        card.addView(timeCol)

        // Right: Two circular action buttons (Pause/Resume + Open App)
        val playBtn = FrameLayout(this).apply {
            val s = dpToPx(32f)
            layoutParams = LinearLayout.LayoutParams(s, s).apply {
                marginStart = dpToPx(4f)
                marginEnd = dpToPx(6f)
            }
            setOnClickListener {
                triggerHaptic()
                togglePlayPause()
                resetAutoCollapseTimer()
            }
        }
        val playIcon = ImageView(this).apply {
            val s = dpToPx(15f)
            layoutParams = FrameLayout.LayoutParams(s, s, Gravity.CENTER)
        }
        playBtn.addView(playIcon)
        expandedPlayBtn = playBtn
        expandedPlayIcon = playIcon
        card.addView(playBtn)

        val openBtn = FrameLayout(this).apply {
            val s = dpToPx(32f)
            layoutParams = LinearLayout.LayoutParams(s, s)
            setOnClickListener {
                triggerHaptic()
                openApp()
            }
        }
        val openIcon = ImageView(this).apply {
            val s = dpToPx(15f)
            layoutParams = FrameLayout.LayoutParams(s, s, Gravity.CENTER)
            setImageResource(android.R.drawable.ic_menu_revert)
        }
        openBtn.addView(openIcon)
        expandedOpenBtn = openBtn
        expandedOpenIcon = openIcon
        card.addView(openBtn)

        return card
    }

    private fun setupDismissTarget(layoutType: Int) {
        val dParams = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            y = dpToPx(64f)
        }
        dismissParams = dParams

        val crossView = DismissCrossTargetView(this)
        dismissCrossView = crossView

        val target = FrameLayout(this).apply {
            val size = dpToPx(56f)
            layoutParams = FrameLayout.LayoutParams(size, size)
            addView(crossView)
            visibility = View.GONE
            alpha = 0f
            scaleX = 0.5f
            scaleY = 0.5f
        }
        dismissTargetView = target

        try {
            windowManager?.addView(target, dParams)
        } catch (_: Exception) {}
    }

    private fun showDismissTarget() {
        val target = dismissTargetView ?: return
        if (isDismissShowing) return
        isDismissShowing = true
        target.visibility = View.VISIBLE
        target.animate()
            .alpha(1f)
            .scaleX(1f)
            .scaleY(1f)
            .setDuration(180)
            .setInterpolator(OvershootInterpolator(1.15f))
            .start()
    }

    private fun hideDismissTarget(onComplete: (() -> Unit)? = null) {
        val target = dismissTargetView ?: return
        if (!isDismissShowing) {
            onComplete?.invoke()
            return
        }
        isDismissShowing = false
        isHoveringDismiss = false
        dismissCrossView?.isDropTargetHovered = false
        target.animate()
            .alpha(0f)
            .scaleX(0.5f)
            .scaleY(0.5f)
            .setDuration(160)
            .setInterpolator(DecelerateInterpolator())
            .withEndAction {
                target.visibility = View.GONE
                onComplete?.invoke()
            }
            .start()
    }

    private fun checkDismissHover(currentWidth: Int, currentHeight: Int) {
        val params = windowLayoutParams ?: return
        val screenWidth = resources.displayMetrics.widthPixels
        val screenHeight = resources.displayMetrics.heightPixels

        val centerX = params.x + currentWidth / 2f
        val centerY = params.y + currentHeight / 2f

        val dismissCenterX = screenWidth / 2f
        val dismissCenterY = screenHeight - dpToPx(64f + 28f).toFloat()

        val dist = hypot((centerX - dismissCenterX).toDouble(), (centerY - dismissCenterY).toDouble()).toFloat()
        val threshold = dpToPx(76f).toFloat()

        val hovering = dist < threshold
        if (hovering != isHoveringDismiss) {
            isHoveringDismiss = hovering
            dismissCrossView?.isDropTargetHovered = hovering
            if (hovering) {
                triggerHaptic()
                dismissTargetView?.animate()?.scaleX(1.22f)?.scaleY(1.22f)?.setDuration(130)?.start()
            } else {
                dismissTargetView?.animate()?.scaleX(1.0f)?.scaleY(1.0f)?.setDuration(130)?.start()
            }
        }
    }

    private fun setupBadgeInteractions(badge: View, params: WindowManager.LayoutParams) {
        var initialX = 0
        var initialY = 0
        var initialTouchX = 0f
        var initialTouchY = 0f
        var isDragging = false
        var touchStartTime = 0L
        val badgeSize = dpToPx(54f)

        badge.setOnTouchListener { _, event ->
            if (isTransitioning) return@setOnTouchListener true

            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialX = params.x
                    initialY = params.y
                    initialTouchX = event.rawX
                    initialTouchY = event.rawY
                    isDragging = false
                    touchStartTime = System.currentTimeMillis()
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - initialTouchX).toInt()
                    val dy = (event.rawY - initialTouchY).toInt()
                    if (abs(dx) > 10 || abs(dy) > 10) {
                        if (!isDragging) {
                            isDragging = true
                            showDismissTarget()
                        }
                    }
                    if (isDragging) {
                        val screenHeight = resources.displayMetrics.heightPixels
                        params.x = initialX + dx
                        params.y = (initialY + dy).coerceIn(dpToPx(32f), screenHeight - dpToPx(90f))
                        try {
                            windowManager?.updateViewLayout(rootView, params)
                        } catch (_: Exception) {}
                        checkDismissHover(badgeSize, badgeSize)
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    val duration = System.currentTimeMillis() - touchStartTime
                    val totalDx = abs(event.rawX - initialTouchX)
                    val totalDy = abs(event.rawY - initialTouchY)

                    if (isHoveringDismiss) {
                        triggerHaptic()
                        hideDismissTarget {
                            hide(this@FloatingTimerOverlayService)
                        }
                    } else if (isDragging) {
                        hideDismissTarget()
                        snapToNearestEdge(badgeSize)
                    } else if (totalDx < 15 && totalDy < 15 && duration < 350) {
                        val now = System.currentTimeMillis()
                        if (now - lastBadgeTapTime < 300L) {
                            lastBadgeTapTime = 0L
                            openApp()
                        } else {
                            lastBadgeTapTime = now
                            transitionToState(OverlayState.EXPANDED_CARD, animate = true)
                        }
                    }
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    hideDismissTarget()
                    true
                }
                else -> false
            }
        }
    }

    private fun setupExpandedCardInteractions(card: View, params: WindowManager.LayoutParams) {
        var initialX = 0
        var initialY = 0
        var initialTouchX = 0f
        var initialTouchY = 0f
        var isDragging = false
        var touchStartTime = 0L
        val cardW = dpToPx(196f)
        val cardH = dpToPx(68f)

        card.setOnTouchListener { _, event ->
            if (isTransitioning) return@setOnTouchListener true

            if (event.action == MotionEvent.ACTION_OUTSIDE) {
                transitionToState(OverlayState.CIRCULAR_BADGE, animate = true)
                return@setOnTouchListener true
            }

            if (isTouchInsideView(expandedPlayBtn, event.rawX, event.rawY) ||
                isTouchInsideView(expandedOpenBtn, event.rawX, event.rawY)
            ) {
                resetAutoCollapseTimer()
                return@setOnTouchListener false
            }

            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    cancelAutoCollapseTimer()
                    initialX = params.x
                    initialY = params.y
                    initialTouchX = event.rawX
                    initialTouchY = event.rawY
                    isDragging = false
                    touchStartTime = System.currentTimeMillis()
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - initialTouchX).toInt()
                    val dy = (event.rawY - initialTouchY).toInt()
                    if (abs(dx) > 12 || abs(dy) > 12) {
                        if (!isDragging) {
                            isDragging = true
                            showDismissTarget()
                        }
                    }
                    if (isDragging) {
                        val screenHeight = resources.displayMetrics.heightPixels
                        params.x = initialX + dx
                        params.y = (initialY + dy).coerceIn(dpToPx(32f), screenHeight - cardH - dpToPx(36f))
                        try {
                            windowManager?.updateViewLayout(rootView, params)
                        } catch (_: Exception) {}
                        checkDismissHover(cardW, cardH)
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    val duration = System.currentTimeMillis() - touchStartTime
                    val totalDx = abs(event.rawX - initialTouchX)
                    val totalDy = abs(event.rawY - initialTouchY)

                    if (isHoveringDismiss) {
                        triggerHaptic()
                        hideDismissTarget {
                            hide(this@FloatingTimerOverlayService)
                        }
                    } else if (isDragging) {
                        hideDismissTarget()
                        snapToNearestEdge(cardW)
                        resetAutoCollapseTimer()
                    } else if (totalDx < 15 && totalDy < 15 && duration < 350) {
                        // Tapping the card body collapses cleanly back to the 54dp circular badge
                        transitionToState(OverlayState.CIRCULAR_BADGE, animate = true)
                    } else {
                        resetAutoCollapseTimer()
                    }
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    hideDismissTarget()
                    resetAutoCollapseTimer()
                    true
                }
                else -> false
            }
        }
    }

    private fun isTouchInsideView(view: View?, rawX: Float, rawY: Float): Boolean {
        if (view == null || view.visibility != View.VISIBLE) return false
        val location = IntArray(2)
        view.getLocationOnScreen(location)
        val left = location[0]
        val top = location[1]
        val right = left + view.width
        val bottom = top + view.height
        val slop = dpToPx(6f)
        return rawX >= (left - slop) && rawX <= (right + slop) &&
            rawY >= (top - slop) && rawY <= (bottom + slop)
    }

    private fun transitionToState(targetState: OverlayState, animate: Boolean) {
        if (currentState == targetState || isTransitioning) return
        val params = windowLayoutParams ?: return
        val badge = circleBadgeView ?: return
        val expanded = expandedCardContainer ?: return

        cancelAutoCollapseTimer()

        val screenWidth = resources.displayMetrics.widthPixels
        val screenHeight = resources.displayMetrics.heightPixels
        val margin = dpToPx(12f)
        val badgeSize = dpToPx(54f)
        val cardW = dpToPx(196f)
        val cardH = dpToPx(68f)

        val currentW = if (currentState == OverlayState.CIRCULAR_BADGE) badgeSize else cardW
        val isOnRight = (params.x + currentW / 2) >= screenWidth / 2

        val startX = params.x
        val targetX = if (targetState == OverlayState.EXPANDED_CARD) {
            if (isOnRight) screenWidth - cardW - margin else margin
        } else {
            if (isOnRight) screenWidth - badgeSize - margin else margin
        }

        val startY = params.y
        val targetY = if (targetState == OverlayState.EXPANDED_CARD) {
            (params.y - (cardH - badgeSize) / 2).coerceIn(dpToPx(32f), screenHeight - cardH - dpToPx(36f))
        } else {
            (params.y + (cardH - badgeSize) / 2).coerceIn(dpToPx(32f), screenHeight - badgeSize - dpToPx(36f))
        }

        currentState = targetState

        if (!animate) {
            params.x = targetX
            params.y = targetY
            if (targetState == OverlayState.EXPANDED_CARD) {
                badge.visibility = View.GONE
                expanded.visibility = View.VISIBLE
                expanded.alpha = 1f
                expanded.scaleX = 1f
                expanded.scaleY = 1f
                resetAutoCollapseTimer()
            } else {
                expanded.visibility = View.GONE
                badge.visibility = View.VISIBLE
                badge.alpha = 1f
                badge.scaleX = 1f
                badge.scaleY = 1f
            }
            try {
                windowManager?.updateViewLayout(rootView, params)
            } catch (_: Exception) {}
            return
        }

        isTransitioning = true

        if (targetState == OverlayState.EXPANDED_CARD) {
            expanded.visibility = View.VISIBLE
            expanded.alpha = 0f
            expanded.scaleX = 0.82f
            expanded.scaleY = 0.82f

            ValueAnimator.ofFloat(0f, 1f).apply {
                duration = 200
                interpolator = OvershootInterpolator(1.06f)
                addUpdateListener { va ->
                    val f = va.animatedFraction
                    params.x = (startX + (targetX - startX) * f).toInt()
                    params.y = (startY + (targetY - startY) * f).toInt()

                    badge.alpha = (1f - f * 1.6f).coerceIn(0f, 1f)
                    badge.scaleX = 1f - f * 0.2f
                    badge.scaleY = 1f - f * 0.2f

                    expanded.alpha = (f * 1.5f).coerceIn(0f, 1f)
                    expanded.scaleX = 0.82f + f * 0.18f
                    expanded.scaleY = 0.82f + f * 0.18f

                    try {
                        windowManager?.updateViewLayout(rootView, params)
                    } catch (_: Exception) {}
                }
                addListener(object : AnimatorListenerAdapter() {
                    override fun onAnimationEnd(animation: Animator) {
                        badge.visibility = View.GONE
                        badge.alpha = 1f
                        badge.scaleX = 1f
                        badge.scaleY = 1f
                        isTransitioning = false
                        resetAutoCollapseTimer()
                    }
                })
                start()
            }
        } else {
            badge.visibility = View.VISIBLE
            badge.alpha = 0f
            badge.scaleX = 0.8f
            badge.scaleY = 0.8f

            ValueAnimator.ofFloat(0f, 1f).apply {
                duration = 200
                interpolator = DecelerateInterpolator()
                addUpdateListener { va ->
                    val f = va.animatedFraction
                    params.x = (startX + (targetX - startX) * f).toInt()
                    params.y = (startY + (targetY - startY) * f).toInt()

                    expanded.alpha = (1f - f * 1.6f).coerceIn(0f, 1f)
                    expanded.scaleX = 1f - f * 0.15f
                    expanded.scaleY = 1f - f * 0.15f

                    badge.alpha = (f * 1.5f).coerceIn(0f, 1f)
                    badge.scaleX = 0.8f + f * 0.2f
                    badge.scaleY = 0.8f + f * 0.2f

                    try {
                        windowManager?.updateViewLayout(rootView, params)
                    } catch (_: Exception) {}
                }
                addListener(object : AnimatorListenerAdapter() {
                    override fun onAnimationEnd(animation: Animator) {
                        expanded.visibility = View.GONE
                        expanded.alpha = 1f
                        expanded.scaleX = 1f
                        expanded.scaleY = 1f
                        isTransitioning = false
                    }
                })
                start()
            }
        }
    }

    private fun resetAutoCollapseTimer() {
        uiHandler.removeCallbacks(collapseRunnable)
        if (currentState == OverlayState.EXPANDED_CARD) {
            uiHandler.postDelayed(collapseRunnable, AUTO_COLLAPSE_DELAY_MS)
        }
    }

    private fun cancelAutoCollapseTimer() {
        uiHandler.removeCallbacks(collapseRunnable)
    }

    private fun snapToNearestEdge(currentWidth: Int) {
        val params = windowLayoutParams ?: return
        val screenWidth = resources.displayMetrics.widthPixels
        val margin = dpToPx(12f)
        val targetX = if (params.x + currentWidth / 2 < screenWidth / 2) {
            margin
        } else {
            screenWidth - currentWidth - margin
        }

        ValueAnimator.ofInt(params.x, targetX).apply {
            duration = 210
            interpolator = DecelerateInterpolator()
            addUpdateListener { anim ->
                params.x = anim.animatedValue as Int
                try {
                    windowManager?.updateViewLayout(rootView, params)
                } catch (_: Exception) {}
            }
            start()
        }
    }

    private fun togglePlayPause() {
        val nextRunningState = !isRunning
        isRunning = nextRunningState

        val actionIntent = Intent(this, AreteNotificationActionReceiver::class.java).apply {
            action = if (nextRunningState) {
                AreteNotificationHelper.ACTION_FOCUS_RESUME
            } else {
                AreteNotificationHelper.ACTION_FOCUS_PAUSE
            }
        }
        sendBroadcast(actionIntent)
        MainActivity.sendTimerAction(if (nextRunningState) "resume" else "pause")

        updateUiState()
    }

    private fun openApp() {
        cancelAutoCollapseTimer()
        hideDismissTarget()
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("action", "open_focus_view")
        }
        if (launchIntent != null) {
            startActivity(launchIntent)
        }
        MainActivity.sendTimerAction("open_focus_view")
        hide(this)
    }

    private fun updateUiState() {
        val tokens = themeTokens
        val progress = if (totalSeconds > 0) {
            (remainingSeconds.toFloat() / totalSeconds.toFloat()).coerceIn(0f, 1f)
        } else 1.0f

        // Opaque active theme surfaceCard (respects Appearance & Themes slider if explicitly lowered)
        val surfaceFill = withAlpha(tokens.surfaceCard, tokens.overlayOpacity)
        val cardBorder = withAlpha(tokens.primaryAccent, 0.25f)
        val ringTrack = withAlpha(tokens.primaryAccent, 0.20f)
        val ringAccent = tokens.primaryAccent
        val digitsColor = withAlpha(tokens.textPrimary, 1.0f)
        val actionBg = tokens.primaryContainer
        val actionFg = tokens.primaryAccent

        // 1. Update 54dp × 54dp Theme-Synced Circular Badge
        circleBadgeView?.apply {
            this.surfaceColor = surfaceFill
            this.accentColor = ringAccent
            this.trackColor = ringTrack
            this.textColor = digitsColor
            this.progress = progress
            this.timeText = formatBadgeTime(remainingSeconds)
        }

        // 2. Update Clean 196dp × 68dp Compact Expanded Card
        expandedCardContainer?.background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dpToPx(18f).toFloat()
            setColor(surfaceFill)
            setStroke(dpToPx(1f), cardBorder)
        }

        expandedRingView?.apply {
            this.progress = progress
            this.accentColor = ringAccent
            this.trackColor = ringTrack
            this.isTimerActive = isRunning
        }

        expandedTimerText?.apply {
            text = formatPillTime(remainingSeconds)
            setTextColor(digitsColor)
        }

        expandedStatusBadge?.apply {
            text = if (isBreak) "BREAK" else if (isRunning) "FOCUS ACTIVE" else "PAUSED"
            setTextColor(ringAccent)
        }

        expandedPlayBtn?.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(actionBg)
        }
        expandedPlayIcon?.apply {
            setImageResource(
                if (isRunning) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play
            )
            setColorFilter(actionFg)
        }

        expandedOpenBtn?.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(actionBg)
        }
        expandedOpenIcon?.setColorFilter(actionFg)
    }

    private fun removeOverlayView() {
        cancelAutoCollapseTimer()
        hideDismissTarget()
        if (dismissTargetView != null && windowManager != null) {
            try {
                windowManager?.removeView(dismissTargetView)
            } catch (_: Exception) {}
            dismissTargetView = null
            dismissCrossView = null
        }
        if (rootView != null && windowManager != null) {
            try {
                windowManager?.removeView(rootView)
            } catch (_: Exception) {}
            rootView = null
            circleBadgeView = null
            expandedCardContainer = null
            expandedRingView = null
            expandedTimerText = null
            expandedStatusBadge = null
            expandedPlayBtn = null
            expandedPlayIcon = null
            expandedOpenBtn = null
            expandedOpenIcon = null
            isOverlayShowing = false
        }
    }

    override fun onDestroy() {
        cancelAutoCollapseTimer()
        removeOverlayView()
        super.onDestroy()
    }

    /**
     * Default Collapsed State: 54dp × 54dp Theme-Synced Circular Badge.
     * - Opaque surfaceCard fill + subtle ambient shadow.
     * - 3.5dp outer progress ring in primaryAccent over 20% opacity track.
     * - Clean centered Barlow Condensed Bold 16sp tabular minutes ("13m") in textPrimary.
     */
    inner class CircularBadgeView(context: Context) : View(context) {

        private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
        }

        private val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
        }

        private val progressPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
        }

        private val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER
            typeface = barlowBoldTypeface ?: Typeface.create("sans-serif-condensed", Typeface.BOLD)
            fontFeatureSettings = "tnum"
        }

        private val arcRect = RectF()

        var surfaceColor: Int = Color.WHITE
            set(value) {
                field = value
                invalidate()
            }

        var accentColor: Int = Color.parseColor("#1F4E3D")
            set(value) {
                field = value
                invalidate()
            }

        var trackColor: Int = Color.argb(51, 31, 78, 61)
            set(value) {
                field = value
                invalidate()
            }

        var textColor: Int = Color.parseColor("#161817")
            set(value) {
                field = value
                invalidate()
            }

        var progress: Float = 1.0f
            set(value) {
                field = value.coerceIn(0f, 1f)
                invalidate()
            }

        var timeText: String = "25m"
            set(value) {
                field = value
                invalidate()
            }

        init {
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) {
                    outline.setOval(0, 0, maxOf(1, view.width), maxOf(1, view.height))
                }
            }
            elevation = dpToPx(10f).toFloat()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                outlineAmbientShadowColor = Color.parseColor("#2B000000")
                outlineSpotShadowColor = Color.parseColor("#38000000")
            }
        }

        override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
            val size = dpToPx(54f)
            setMeasuredDimension(size, size)
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val w = width.toFloat()
            val h = height.toFloat()
            if (w <= 0f || h <= 0f) return

            val cx = w / 2f
            val cy = h / 2f
            val fullRadius = minOf(w, h) / 2f

            // 1. Opaque active theme surfaceCard circle
            fillPaint.color = surfaceColor
            canvas.drawCircle(cx, cy, fullRadius, fillPaint)

            // 2. Crisp 3.5dp outer circular progress ring
            val stroke = dpToPx(3.5f).toFloat()
            val ringRadius = fullRadius - stroke / 2f - dpToPx(1.5f).toFloat()

            trackPaint.strokeWidth = stroke
            trackPaint.color = trackColor
            canvas.drawCircle(cx, cy, ringRadius, trackPaint)

            progressPaint.strokeWidth = stroke
            progressPaint.color = accentColor
            arcRect.set(cx - ringRadius, cy - ringRadius, cx + ringRadius, cy + ringRadius)
            val sweep = 360f * progress
            if (sweep > 0.5f) {
                canvas.drawArc(arcRect, -90f, sweep, false, progressPaint)
            }

            // 3. Clean centered Barlow Condensed Bold 16sp tabular minutes
            textPaint.color = textColor
            textPaint.textSize = spToPx(16f)
            val fm = textPaint.fontMetrics
            val baselineY = cy - (fm.ascent + fm.descent) / 2f
            canvas.drawText(timeText, cx, baselineY, textPaint)
        }
    }

    /**
     * Compact Circular Progress Ring for the Expanded Control Card.
     */
    inner class CompactProgressRingView(
        context: Context,
        private val ringSizeDp: Float = 22f,
        private val strokeWidthDp: Float = 2.5f
    ) : View(context) {

        private val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
        }

        private val progressPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
        }

        private val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
        }

        private val arcRect = RectF()

        var progress: Float = 1.0f
            set(value) {
                field = value.coerceIn(0f, 1f)
                invalidate()
            }

        var accentColor: Int = Color.parseColor("#1F4E3D")
            set(value) {
                field = value
                invalidate()
            }

        var trackColor: Int = Color.argb(51, 31, 78, 61)
            set(value) {
                field = value
                invalidate()
            }

        var isTimerActive: Boolean = true
            set(value) {
                field = value
                invalidate()
            }

        override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
            val size = dpToPx(ringSizeDp)
            setMeasuredDimension(size, size)
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val w = width.toFloat()
            val h = height.toFloat()
            if (w <= 0f || h <= 0f) return

            val stroke = dpToPx(strokeWidthDp).toFloat()
            trackPaint.strokeWidth = stroke
            trackPaint.color = trackColor

            progressPaint.strokeWidth = stroke
            progressPaint.color = accentColor

            val cx = w / 2f
            val cy = h / 2f
            val radius = (minOf(w, h) - stroke) / 2f

            canvas.drawCircle(cx, cy, radius, trackPaint)

            arcRect.set(cx - radius, cy - radius, cx + radius, cy + radius)
            val sweep = 360f * progress
            if (sweep > 0.5f) {
                canvas.drawArc(arcRect, -90f, sweep, false, progressPaint)
            }

            dotPaint.color = accentColor
            dotPaint.alpha = if (isTimerActive) 255 else 110
            canvas.drawCircle(cx, cy, dpToPx(2.3f).toFloat(), dotPaint)
        }
    }

    /**
     * Native Bottom-Center Dismiss Target ("✕" Cross).
     */
    inner class DismissCrossTargetView(context: Context) : View(context) {
        private val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
        private val crossPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            color = Color.WHITE
        }

        var isDropTargetHovered: Boolean = false
            set(value) {
                if (field != value) {
                    field = value
                    invalidate()
                }
            }

        init {
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) {
                    outline.setOval(0, 0, maxOf(1, view.width), maxOf(1, view.height))
                }
            }
            elevation = dpToPx(14f).toFloat()
        }

        override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
            val s = dpToPx(56f)
            setMeasuredDimension(s, s)
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val w = width.toFloat()
            val h = height.toFloat()
            val cx = w / 2f
            val cy = h / 2f
            val radius = minOf(w, h) / 2f - dpToPx(2f).toFloat()

            if (isDropTargetHovered) {
                bgPaint.color = Color.parseColor("#E11D48")
                strokePaint.color = Color.parseColor("#FDA4AF")
            } else {
                bgPaint.color = Color.argb(215, 22, 24, 23)
                strokePaint.color = Color.argb(75, 255, 255, 255)
            }
            strokePaint.strokeWidth = dpToPx(1.5f).toFloat()

            canvas.drawCircle(cx, cy, radius, bgPaint)
            canvas.drawCircle(cx, cy, radius, strokePaint)

            val arm = dpToPx(9f).toFloat()
            crossPaint.strokeWidth = dpToPx(2.5f).toFloat()

            canvas.drawLine(cx - arm, cy - arm, cx + arm, cy + arm, crossPaint)
            canvas.drawLine(cx - arm, cy + arm, cx + arm, cy - arm, crossPaint)
        }
    }
}
