package com.arete.app.arete

import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Outline
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.ClipDrawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.LayerDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewOutlineProvider
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import androidx.core.content.res.ResourcesCompat
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Unified ReGain-style overlay manager rendering:
 * 1. Top Live Usage & Session Countdown Pill
 * 2. Pre-limit Warning Reminder Toast Banner
 * 3. Mindful "How long do you want to use this app?" Session Prompt
 * 4. "The app is blocked" + "Number of emergency use" Full-Screen Block Card
 */
object LiveUsageOverlayController {

    private const val TAG = "LiveUsageOverlay"
    private const val PREFS_NAME = "arete_live_usage_overlay_prefs"
    private const val KEY_PILL_X = "top_pill_x"
    private const val KEY_PILL_Y = "top_pill_y"

    private val mainHandler = Handler(Looper.getMainLooper())

    private var pillWm: WindowManager? = null
    private var pillContainer: LinearLayout? = null
    private var pillDotView: View? = null
    private var pillTextView: TextView? = null
    private var pillParams: WindowManager.LayoutParams? = null
    private var pillUsingAccessibilityType: Boolean = false
    private var pillDragging: Boolean = false
    private var pillMutedUntilMs: Long = 0L

    private var reminderWm: WindowManager? = null
    private var reminderView: TextView? = null
    private var reminderDismissRunnable: Runnable? = null

    private var gateWm: WindowManager? = null
    private var gateView: FrameLayout? = null
    private var gatePackage: String? = null
    private var gateMode: String? = null // "prompt" or "blocked"
    private var gateUsingAccessibilityType: Boolean = false
    private var gateUsingCustomMedia: Boolean = false

    @Volatile
    private var lastEvaluatedPackage: String? = null

    @Volatile
    private var lastEvaluatedClass: String? = null

    fun isGateShowingFor(packageName: String?): Boolean =
        gateView != null && !packageName.isNullOrBlank() && gatePackage == packageName

    fun isAnyGateShowing(): Boolean = gateView != null

    fun recheckNow(context: Context) {
        val pkg = lastEvaluatedPackage
        val cls = lastEvaluatedClass
        if (!pkg.isNullOrBlank()) {
            evaluateAndApply(context.applicationContext, pkg, cls)
        } else {
            mainHandler.post {
                hideGateImmediate()
                hideTopPillImmediate()
            }
        }
    }

    fun hideAll(context: Context) {
        mainHandler.post {
            hideGateImmediate()
            hideTopPillImmediate()
            hideReminderBannerImmediate()
        }
    }

    fun evaluateAndApply(
        context: Context,
        foregroundPackage: String?,
        activityClassName: String? = null
    ) {
        val appCtx = context.applicationContext
        lastEvaluatedPackage = foregroundPackage
        lastEvaluatedClass = activityClassName

        if (FocusShieldPreferences.isUltraFocusLockActive(appCtx) ||
            MainActivity.isMainActivityForeground ||
            !ScreenTimeHelper.isDeviceAwakeAndUnlocked(appCtx)
        ) {
            mainHandler.post {
                hideGateImmediate()
                hideTopPillImmediate()
            }
            return
        }

        if (PaymentSafetyHelper.shouldSuppressOverlays(foregroundPackage, activityClassName)) {
            if (PaymentSafetyHelper.isPaymentOrUpiContext(foregroundPackage, activityClassName)) {
                PaymentSafetyHelper.markPaymentInteractionNow()
            }
            FloatingTimerOverlayService.suppressForPayment(appCtx)
            mainHandler.post {
                hideGateImmediate()
                hideTopPillImmediate()
                hideReminderBannerImmediate()
            }
            return
        }

        // If Focus Shield is blocking this package during a focus session, defer to FocusShield
        if (FocusShieldPreferences.isShieldActive(appCtx) &&
            !foregroundPackage.isNullOrBlank() &&
            FocusShieldPreferences.getBlockedPackages(appCtx).contains(foregroundPackage)
        ) {
            mainHandler.post {
                hideGateImmediate()
                hideTopPillImmediate()
            }
            return
        }

        val decision = AppDailyLimitManager.evaluateForegroundApp(
            context = appCtx,
            packageName = foregroundPackage,
            activityClassName = activityClassName,
            isOverlayBlockingCurrently = isGateShowingFor(foregroundPackage)
        )

        mainHandler.post {
            applyDecisionOnMain(appCtx, decision)
        }
    }

    private fun applyDecisionOnMain(
        context: Context,
        decision: AppDailyLimitManager.ForegroundDecision
    ) {
        when (decision) {
            is AppDailyLimitManager.ForegroundDecision.SystemOrEssential -> {
                hideGateImmediate()
                hideTopPillImmediate()
            }

            is AppDailyLimitManager.ForegroundDecision.UnlimitedApp -> {
                hideGateImmediate()
                val pillMode = AppDailyLimitManager.getTopPillMode(context)
                if (pillMode == "all" && decision.usedSecondsToday >= 0) {
                    val text = "${decision.appName} • ${formatDurationCompact(decision.usedSecondsToday)}"
                    showOrUpdateTopPill(
                        context = context,
                        text = text,
                        dotColor = Color.parseColor("#60A5FA"),
                        borderColor = Color.parseColor("#4460A5FA")
                    )
                } else {
                    hideTopPillImmediate()
                }
            }

            is AppDailyLimitManager.ForegroundDecision.AskIntentionalDuration -> {
                hideTopPillImmediate()
                showMindfulPromptOverlay(context, decision)
            }

            is AppDailyLimitManager.ForegroundDecision.ActiveSessionAllowed -> {
                hideGateImmediate()
                if (!decision.warningMessage.isNullOrBlank()) {
                    showReminderBanner(context, decision.warningMessage)
                }
                val pillMode = AppDailyLimitManager.getTopPillMode(context)
                if (pillMode != "off") {
                    val sessionClock = formatClock(decision.sessionRemainingSeconds)
                    val todayLabel = formatDurationCompact(decision.usedSecondsToday)
                    val limitLabel = formatMinutesCompact(decision.limitMinutes)
                    val isLow = decision.sessionRemainingSeconds <= 60 || decision.remainingDailySeconds <= 300
                    val text = "${decision.appName} • $sessionClock • $todayLabel/$limitLabel"
                    showOrUpdateTopPill(
                        context = context,
                        text = text,
                        dotColor = if (isLow) Color.parseColor("#F59E0B") else Color.parseColor("#34D399"),
                        borderColor = if (isLow) Color.parseColor("#88F59E0B") else Color.parseColor("#5534D399")
                    )
                } else {
                    hideTopPillImmediate()
                }
            }

            is AppDailyLimitManager.ForegroundDecision.DailyTrackedAllowed -> {
                hideGateImmediate()
                if (!decision.warningMessage.isNullOrBlank()) {
                    showReminderBanner(context, decision.warningMessage)
                }
                val pillMode = AppDailyLimitManager.getTopPillMode(context)
                if (pillMode != "off") {
                    val todayLabel = formatDurationCompact(decision.usedSecondsToday)
                    val limitLabel = formatMinutesCompact(decision.limitMinutes)
                    val isLow = decision.remainingDailySeconds <= 300
                    val text = "${decision.appName} • $todayLabel / $limitLabel"
                    showOrUpdateTopPill(
                        context = context,
                        text = text,
                        dotColor = if (isLow) Color.parseColor("#F59E0B") else Color.parseColor("#34D399"),
                        borderColor = if (isLow) Color.parseColor("#88F59E0B") else Color.parseColor("#5534D399")
                    )
                } else {
                    hideTopPillImmediate()
                }
            }

            is AppDailyLimitManager.ForegroundDecision.ActiveEmergencyPass -> {
                hideGateImmediate()
                if (!decision.warningMessage.isNullOrBlank()) {
                    showReminderBanner(context, decision.warningMessage)
                }
                val clock = formatClock(decision.emergencyRemainingSeconds)
                showOrUpdateTopPill(
                    context = context,
                    text = "Emergency • $clock • ${decision.appName}",
                    dotColor = Color.parseColor("#EF4444"),
                    borderColor = Color.parseColor("#99EF4444"),
                    bypassMute = true
                )
            }

            is AppDailyLimitManager.ForegroundDecision.DailyLimitBlocked -> {
                hideTopPillImmediate()
                showDailyLimitBlockedOverlay(context, decision)
            }
        }
    }

    // --- 1. Window Attachment Helpers (Accessibility first for gates, Application Overlay first for passive pills) ---

    private fun resolveOverlayTarget(
        context: Context,
        preferApplicationOverlay: Boolean = false
    ): Pair<WindowManager, Int>? {
        val canDraw = Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(context)
        if (preferApplicationOverlay && canDraw) {
            val wm = context.applicationContext.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            }
            if (wm != null) return wm to type
        }
        val accService = FocusShieldAccessibilityService.instance
        if (accService != null) {
            val wm = accService.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
            if (wm != null) {
                return wm to WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY
            }
        }
        if (canDraw) {
            val wm = context.applicationContext.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            }
            if (wm != null) return wm to type
        }
        return null
    }

    private fun goHomeCleanly(context: Context) {
        val acc = FocusShieldAccessibilityService.instance
        if (acc != null) {
            try {
                acc.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME)
                return
            } catch (_: Throwable) {}
        }
        try {
            val home = Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_HOME)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            context.startActivity(home)
        } catch (_: Throwable) {}
    }

    private fun openAreteApp(context: Context) {
        try {
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (launch != null) {
                launch.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                context.startActivity(launch)
            }
        } catch (_: Throwable) {}
    }

    // --- 2. Top Live Usage Pill ---

    @SuppressLint("ClickableViewAccessibility")
    private fun showOrUpdateTopPill(
        context: Context,
        text: String,
        dotColor: Int,
        borderColor: Int,
        bypassMute: Boolean = false
    ) {
        if (PaymentSafetyHelper.shouldSuppressOverlays(lastEvaluatedPackage, lastEvaluatedClass)) {
            hideGateImmediate()
            hideTopPillImmediate()
            hideReminderBannerImmediate()
            return
        }
        val now = System.currentTimeMillis()
        if (!bypassMute && now < pillMutedUntilMs) {
            hideTopPillImmediate()
            return
        }

        val target = resolveOverlayTarget(context, preferApplicationOverlay = true) ?: return
        val (wm, winType) = target
        val useAcc = winType == WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY

        val existing = pillContainer
        if (existing != null && existing.isAttachedToWindow && pillUsingAccessibilityType == useAcc) {
            pillTextView?.text = text
            (pillDotView?.background as? GradientDrawable)?.setColor(dotColor)
            (existing.background as? GradientDrawable)?.setStroke(dpPx(context, 1.2f), borderColor)
            return
        }

        hideTopPillImmediate()

        val uiCtx = if (useAcc) (FocusShieldAccessibilityService.instance ?: context.applicationContext) else context.applicationContext
        val container = LinearLayout(uiCtx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dpPx(uiCtx, 10f), dpPx(uiCtx, 5f), dpPx(uiCtx, 8f), dpPx(uiCtx, 5f))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dpPx(uiCtx, 999f).toFloat()
                setColor(Color.parseColor("#E610141D"))
                setStroke(dpPx(uiCtx, 1.2f), borderColor)
            }
            elevation = dpPx(uiCtx, 8f).toFloat()
        }

        val dot = View(uiCtx).apply {
            val sz = dpPx(uiCtx, 7.5f)
            layoutParams = LinearLayout.LayoutParams(sz, sz).apply {
                marginEnd = dpPx(uiCtx, 7f)
            }
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(dotColor)
            }
        }
        pillDotView = dot
        container.addView(dot)

        val labelTv = TextView(uiCtx).apply {
            this.text = text
            setTextColor(Color.parseColor("#F8FAFC"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            maxLines = 1
            includeFontPadding = false
        }
        pillTextView = labelTv
        container.addView(labelTv)

        val closeBtn = TextView(uiCtx).apply {
            this.text = "✕"
            setTextColor(Color.parseColor("#94A3B8"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
            setPadding(dpPx(uiCtx, 8f), 0, dpPx(uiCtx, 2f), 0)
        }
        container.addView(closeBtn)

        val dm = uiCtx.resources.displayMetrics
        val prefs = uiCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val defaultX = (dm.widthPixels - dpPx(uiCtx, 200f)).coerceAtLeast(dpPx(uiCtx, 12f)) / 2
        val defaultY = getStatusBarHeightPx(uiCtx) + dpPx(uiCtx, 6f)
        val savedX = prefs.getInt(KEY_PILL_X, defaultX).coerceIn(dpPx(uiCtx, 8f), (dm.widthPixels - dpPx(uiCtx, 120f)).coerceAtLeast(dpPx(uiCtx, 16f)))
        val savedY = prefs.getInt(KEY_PILL_Y, defaultY).coerceIn(dpPx(uiCtx, 8f), (dm.heightPixels - dpPx(uiCtx, 80f)).coerceAtLeast(dpPx(uiCtx, 48f)))

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            winType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = savedX
            y = savedY
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }

        attachPillDrag(uiCtx, container, closeBtn, params, wm)

        try {
            wm.addView(container, params)
            pillWm = wm
            pillContainer = container
            pillParams = params
            pillUsingAccessibilityType = useAcc
        } catch (t: Throwable) {
            Log.w(TAG, "Unable to attach top pill: ${t.message}")
            pillContainer = null
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun attachPillDrag(
        context: Context,
        view: View,
        closeBtn: View,
        params: WindowManager.LayoutParams,
        wm: WindowManager
    ) {
        val touchSlop = ViewConfiguration.get(context).scaledTouchSlop
        var startRawX = 0f
        var startRawY = 0f
        var startX = 0
        var startY = 0

        fun isInsideClose(rawX: Float, rawY: Float): Boolean {
            val loc = IntArray(2)
            closeBtn.getLocationOnScreen(loc)
            val slop = dpPx(context, 8f)
            return rawX >= loc[0] - slop && rawX <= loc[0] + closeBtn.width + slop &&
                rawY >= loc[1] - slop && rawY <= loc[1] + closeBtn.height + slop
        }

        view.setOnTouchListener { v, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    startRawX = event.rawX
                    startRawY = event.rawY
                    startX = params.x
                    startY = params.y
                    pillDragging = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - startRawX
                    val dy = event.rawY - startRawY
                    if (!pillDragging && (abs(dx) > touchSlop || abs(dy) > touchSlop)) {
                        pillDragging = true
                    }
                    if (pillDragging) {
                        val dm = context.resources.displayMetrics
                        val w = if (v.width > 0) v.width else dpPx(context, 160f)
                        val h = if (v.height > 0) v.height else dpPx(context, 32f)
                        params.x = (startX + dx.toInt()).coerceIn(dpPx(context, 6f), (dm.widthPixels - w - dpPx(context, 6f)).coerceAtLeast(8))
                        params.y = (startY + dy.toInt()).coerceIn(dpPx(context, 8f), (dm.heightPixels - h - dpPx(context, 16f)).coerceAtLeast(16))
                        try {
                            wm.updateViewLayout(v, params)
                        } catch (_: Throwable) {}
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (pillDragging) {
                        pillDragging = false
                        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                            .putInt(KEY_PILL_X, params.x)
                            .putInt(KEY_PILL_Y, params.y)
                            .apply()
                    } else if (isInsideClose(event.rawX, event.rawY)) {
                        pillMutedUntilMs = System.currentTimeMillis() + 5 * 60_000L
                        hideTopPillImmediate()
                    } else {
                        openAreteApp(context)
                    }
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    pillDragging = false
                    true
                }
                else -> false
            }
        }
    }

    private fun hideTopPillImmediate() {
        val v = pillContainer
        val wm = pillWm
        pillContainer = null
        pillDotView = null
        pillTextView = null
        pillParams = null
        pillWm = null
        pillDragging = false
        if (v != null && wm != null) {
            try {
                if (v.isAttachedToWindow) wm.removeViewImmediate(v) else wm.removeView(v)
            } catch (_: Throwable) {}
        }
    }

    // --- 3. Transient Pre-Limit Warning Banner ---

    private fun showReminderBanner(context: Context, message: String) {
        if (PaymentSafetyHelper.shouldSuppressOverlays(lastEvaluatedPackage, lastEvaluatedClass)) {
            hideReminderBannerImmediate()
            return
        }
        val target = resolveOverlayTarget(context, preferApplicationOverlay = true) ?: return
        val (wm, winType) = target
        val useAcc = winType == WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY
        hideReminderBannerImmediate()

        val uiCtx = if (useAcc) (FocusShieldAccessibilityService.instance ?: context.applicationContext) else context.applicationContext
        val tv = TextView(uiCtx).apply {
            text = message
            setTextColor(Color.parseColor("#FEF3C7"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(dpPx(uiCtx, 16f), dpPx(uiCtx, 10f), dpPx(uiCtx, 16f), dpPx(uiCtx, 10f))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dpPx(uiCtx, 16f).toFloat()
                setColor(Color.parseColor("#EB291D0B"))
                setStroke(dpPx(uiCtx, 1.5f), Color.parseColor("#F59E0B"))
            }
            elevation = dpPx(uiCtx, 12f).toFloat()
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            winType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = getStatusBarHeightPx(uiCtx) + dpPx(uiCtx, 48f)
        }

        try {
            wm.addView(tv, params)
            reminderWm = wm
            reminderView = tv
            val dismiss = Runnable { hideReminderBannerImmediate() }
            reminderDismissRunnable = dismiss
            mainHandler.postDelayed(dismiss, 4500L)
        } catch (_: Throwable) {}
    }

    private fun hideReminderBannerImmediate() {
        reminderDismissRunnable?.let { mainHandler.removeCallbacks(it) }
        reminderDismissRunnable = null
        val v = reminderView
        val wm = reminderWm
        reminderView = null
        reminderWm = null
        if (v != null && wm != null) {
            try {
                if (v.isAttachedToWindow) wm.removeViewImmediate(v) else wm.removeView(v)
            } catch (_: Throwable) {}
        }
    }

    // --- 4. ReGain Mindful Prompt ("How long do you want to use this app?") ---

    private fun loadOverlayFont(
        context: Context,
        resId: Int,
        fallbackFamily: String,
        style: Int
    ): Typeface {
        return try {
            ResourcesCompat.getFont(context, resId) ?: Typeface.create(fallbackFamily, style)
        } catch (_: Exception) {
            Typeface.create(fallbackFamily, style)
        }
    }

    private fun colorWithAlpha(color: Int, alphaFraction: Float): Int {
        val alpha = (alphaFraction.coerceIn(0f, 1f) * 255f).roundToInt().coerceIn(0, 255)
        return Color.argb(alpha, Color.red(color), Color.green(color), Color.blue(color))
    }

    private fun contrastingForeground(bgColor: Int, isDarkTheme: Boolean): Int {
        val luminance = (0.299 * Color.red(bgColor) +
            0.587 * Color.green(bgColor) +
            0.114 * Color.blue(bgColor)) / 255.0
        return if (luminance > 0.56 || isDarkTheme && luminance > 0.45) {
            Color.parseColor("#111214")
        } else {
            Color.WHITE
        }
    }

    private fun showMindfulPromptOverlay(
        context: Context,
        decision: AppDailyLimitManager.ForegroundDecision.AskIntentionalDuration
    ) {
        if (PaymentSafetyHelper.shouldSuppressOverlays(decision.packageName, lastEvaluatedClass)) {
            hideGateImmediate()
            hideTopPillImmediate()
            return
        }
        val target = resolveOverlayTarget(context) ?: return
        val (wm, winType) = target
        val useAcc = winType == WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY

        if (gateView != null && gatePackage == decision.packageName && gateMode == "prompt" && gateUsingAccessibilityType == useAcc) {
            return
        }

        hideGateImmediate()
        ScreenTimeHelper.onOverlayCoverageStarted(decision.packageName)

        val uiCtx = FocusShieldAccessibilityService.instance ?: context.applicationContext
        val tokens = FloatingTimerOverlayService.loadThemeTokens(uiCtx)

        val barlowBold = loadOverlayFont(uiCtx, R.font.barlow_condensed_bold, "sans-serif-condensed", Typeface.BOLD)
        val jakartaRegular = loadOverlayFont(uiCtx, R.font.plus_jakarta_sans_regular, "sans-serif", Typeface.NORMAL)
        val jakartaMedium = loadOverlayFont(uiCtx, R.font.plus_jakarta_sans_medium, "sans-serif-medium", Typeface.NORMAL)
        val jakartaSemiBold = loadOverlayFont(uiCtx, R.font.plus_jakarta_sans_semibold, "sans-serif-medium", Typeface.BOLD)

        // Transparent backdrop with subtle neutral dark system dim (32% black — zero white/milky wash)
        val root = object : FrameLayout(uiCtx) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP) {
                    hideGateImmediate()
                    goHomeCleanly(uiCtx)
                    return true
                }
                return super.dispatchKeyEvent(event)
            }
        }.apply {
            setBackgroundColor(Color.argb(82, 0, 0, 0))
            isClickable = true
            isFocusable = true
            isFocusableInTouchMode = true
        }

        // Center Check-In Card: opaque surfaceCard, 24dp radius, 24dp padding, 1px hairlineDivider border
        val pad = dpPx(uiCtx, 24f)
        val card = LinearLayout(uiCtx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(pad, pad, pad, pad)
            elevation = dpPx(uiCtx, 22f).toFloat()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                outlineAmbientShadowColor = Color.parseColor("#2E000000")
                outlineSpotShadowColor = Color.parseColor("#42000000")
            }
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dpPx(uiCtx, 24f).toFloat()
                setColor(tokens.surfaceCard)
                setStroke(1, tokens.hairlineDivider)
            }
        }

        // 1. App Identity: 40dp rounded icon + App Name (Plus Jakarta Sans SemiBold 15sp)
        val iconSize = dpPx(uiCtx, 40f)
        val iconRadius = dpPx(uiCtx, 10f).toFloat()
        try {
            val drawable = uiCtx.packageManager.getApplicationIcon(decision.packageName)
            val iconView = ImageView(uiCtx).apply {
                setImageDrawable(drawable)
                scaleType = ImageView.ScaleType.FIT_CENTER
                clipToOutline = true
                outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(view: View, outline: Outline) {
                        outline.setRoundRect(0, 0, view.width, view.height, iconRadius)
                    }
                }
            }
            card.addView(iconView, LinearLayout.LayoutParams(iconSize, iconSize))
        } catch (_: Throwable) {}

        val appNameTv = TextView(uiCtx).apply {
            text = decision.appName
            setTextColor(tokens.textPrimary)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = jakartaSemiBold
            includeFontPadding = false
            gravity = Gravity.CENTER
        }
        card.addView(
            appNameTv,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(uiCtx, 8f) }
        )

        // Unboxed uppercase eyebrow: MINDFUL CHECK-IN (11sp, Plus Jakarta Sans SemiBold, primaryAccent)
        val eyebrowText = if (decision.previousSessionEndedMinutes > 0) {
            "${decision.previousSessionEndedMinutes}M SESSION COMPLETE"
        } else {
            "MINDFUL CHECK-IN"
        }
        val eyebrowTv = TextView(uiCtx).apply {
            text = eyebrowText
            setTextColor(tokens.primaryAccent)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
            typeface = jakartaSemiBold
            isAllCaps = true
            letterSpacing = 0.13f
            includeFontPadding = false
            gravity = Gravity.CENTER
        }
        card.addView(
            eyebrowTv,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(uiCtx, 6f) }
        )

        // 2. Headline Question: Barlow Condensed Bold 24sp, 1.15 line-height
        val titleTv = TextView(uiCtx).apply {
            text = if (decision.previousSessionEndedMinutes > 0) {
                "Time's up! How long now?"
            } else {
                "How long do you want to use ${decision.appName}?"
            }
            setTextColor(tokens.textPrimary)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 24f)
            typeface = barlowBold
            setLineSpacing(0f, 1.15f)
            gravity = Gravity.CENTER
        }
        card.addView(
            titleTv,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(uiCtx, 12f) }
        )

        // 3. Daily Budget Row + Sleek 5dp Rounded Progress Bar
        val totalLimitSec = (decision.limitMinutes * 60).coerceAtLeast(1)
        val usedFraction = (decision.usedSecondsToday.toFloat() / totalLimitSec.toFloat()).coerceIn(0f, 1f)
        val remainingFraction = (1f - usedFraction).coerceIn(0f, 1f)
        val isLowBudget = remainingFraction < 0.20f
        val budgetAccentColor = if (isLowBudget) Color.parseColor("#D97706") else tokens.primaryAccent

        val usedText = formatDurationCompact(decision.usedSecondsToday)
        val limitText = formatMinutesCompact(decision.limitMinutes)
        val remText = formatDurationCompact(decision.remainingDailySeconds)

        val budgetRow = LinearLayout(uiCtx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val usedTv = TextView(uiCtx).apply {
            text = "Used $usedText / $limitText today"
            setTextColor(tokens.textSecondary)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = jakartaMedium
            fontFeatureSettings = "tnum"
            includeFontPadding = false
        }
        val leftTv = TextView(uiCtx).apply {
            text = "$remText left"
            setTextColor(budgetAccentColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = jakartaMedium
            fontFeatureSettings = "tnum"
            includeFontPadding = false
            gravity = Gravity.END
        }
        budgetRow.addView(usedTv, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        budgetRow.addView(leftTv, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        card.addView(
            budgetRow,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(uiCtx, 18f) }
        )

        val trackRadius = dpPx(uiCtx, 999f).toFloat()
        val trackBg = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = trackRadius
            setColor(tokens.surfaceSubtle)
        }
        val progressFill = ClipDrawable(
            GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = trackRadius
                setColor(budgetAccentColor)
            },
            Gravity.START,
            ClipDrawable.HORIZONTAL
        )
        val layerDrawable = LayerDrawable(arrayOf(trackBg, progressFill)).apply {
            setId(0, android.R.id.background)
            setId(1, android.R.id.progress)
        }
        val bar = ProgressBar(uiCtx, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            progress = (usedFraction * 100f).roundToInt().coerceIn(0, 100)
            progressDrawable = layerDrawable
        }
        card.addView(
            bar,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dpPx(uiCtx, 5f)
            ).apply { topMargin = dpPx(uiCtx, 8f) }
        )

        // 4. Single-Row Horizontal Duration Chips (2m, 5m, 10m, remaining budget — max 4 chips)
        val remMins = (decision.remainingDailySeconds / 60).coerceAtLeast(1)
        val chipMinutes = mutableListOf<Int>()
        for (preset in listOf(2, 5, 10)) {
            if (preset < remMins) chipMinutes.add(preset)
        }
        if (!chipMinutes.contains(remMins)) {
            chipMinutes.add(remMins)
        }
        val finalChips = chipMinutes.take(4)

        val chipRow = LinearLayout(uiCtx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val rippleColor = colorWithAlpha(tokens.primaryAccent, 0.16f)
        for ((idx, mins) in finalChips.withIndex()) {
            val chipLabel = if (mins >= 60 && mins % 60 == 0) "${mins / 60}h" else "${mins}m"
            val chipBg = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dpPx(uiCtx, 12f).toFloat()
                setColor(tokens.surfaceSubtle)
                setStroke(1, tokens.hairlineDivider)
            }
            val chipMask = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dpPx(uiCtx, 12f).toFloat()
                setColor(Color.WHITE)
            }
            val chipBtn = TextView(uiCtx).apply {
                text = chipLabel
                setTextColor(tokens.textPrimary)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
                typeface = barlowBold
                fontFeatureSettings = "tnum"
                includeFontPadding = false
                gravity = Gravity.CENTER
                background = RippleDrawable(ColorStateList.valueOf(rippleColor), chipBg, chipMask)
                setOnClickListener {
                    AppDailyLimitManager.startIntentionalSession(uiCtx, decision.packageName, mins)
                    hideGateImmediate()
                    evaluateAndApply(uiCtx, decision.packageName, lastEvaluatedClass)
                }
            }
            chipRow.addView(
                chipBtn,
                LinearLayout.LayoutParams(0, dpPx(uiCtx, 44f), 1f).apply {
                    if (idx < finalChips.size - 1) marginEnd = dpPx(uiCtx, 8f)
                }
            )
        }
        card.addView(
            chipRow,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(uiCtx, 18f) }
        )

        // 5. Primary Mindful CTA: Close App • Stay Mindful (48dp full-pill in primaryAccent)
        val ctaFg = contrastingForeground(tokens.primaryAccent, tokens.isDark)
        val ctaShape = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dpPx(uiCtx, 999f).toFloat()
            setColor(tokens.primaryAccent)
        }
        val ctaMask = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dpPx(uiCtx, 999f).toFloat()
            setColor(Color.WHITE)
        }
        val closeBtn = TextView(uiCtx).apply {
            text = "Close App • Stay Mindful"
            setTextColor(ctaFg)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = jakartaSemiBold
            includeFontPadding = false
            gravity = Gravity.CENTER
            background = RippleDrawable(
                ColorStateList.valueOf(colorWithAlpha(ctaFg, 0.18f)),
                ctaShape,
                ctaMask
            )
            setOnClickListener {
                hideGateImmediate()
                goHomeCleanly(uiCtx)
            }
        }
        card.addView(
            closeBtn,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dpPx(uiCtx, 48f)
            ).apply { topMargin = dpPx(uiCtx, 16f) }
        )

        // 6. Footer Option: Don't ask again for [App] (Track Limit Only)
        val disablePromptBtn = TextView(uiCtx).apply {
            text = "Don't ask again for ${decision.appName} (Track Limit Only)"
            setTextColor(tokens.textSecondary)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = jakartaRegular
            includeFontPadding = false
            gravity = Gravity.CENTER
            setPadding(dpPx(uiCtx, 8f), dpPx(uiCtx, 6f), dpPx(uiCtx, 8f), dpPx(uiCtx, 2f))
            setOnClickListener {
                AppDailyLimitManager.setAppAskBeforeOpen(uiCtx, decision.packageName, false)
                hideGateImmediate()
                evaluateAndApply(uiCtx, decision.packageName, lastEvaluatedClass)
            }
        }
        card.addView(
            disablePromptBtn,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(uiCtx, 14f) }
        )

        attachGateCard(uiCtx, wm, winType, root, card, decision.packageName, "prompt", useAcc)
    }

    // --- 5. ReGain Daily Limit Blocked Overlay ("The app is blocked. Number of emergency use.") ---

    private fun showDailyLimitBlockedOverlay(
        context: Context,
        decision: AppDailyLimitManager.ForegroundDecision.DailyLimitBlocked
    ) {
        if (PaymentSafetyHelper.shouldSuppressOverlays(decision.packageName, lastEvaluatedClass)) {
            hideGateImmediate()
            hideTopPillImmediate()
            return
        }
        val target = resolveOverlayTarget(context) ?: return
        val (wm, winType) = target
        val useAcc = winType == WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY

        val uiCtx = FocusShieldAccessibilityService.instance ?: context.applicationContext
        val wantCustom = CustomBlockingMediaManager.shouldUseCustomBlocking(uiCtx)

        if (gateView != null &&
            gatePackage == decision.packageName &&
            gateMode == "blocked" &&
            gateUsingAccessibilityType == useAcc &&
            gateUsingCustomMedia == wantCustom
        ) {
            return
        }

        hideGateImmediate()
        ScreenTimeHelper.onOverlayCoverageStarted(decision.packageName)

        val customRoot = if (wantCustom) {
            CustomBlockingMediaManager.buildCustomBlockingRoot(uiCtx) {
                hideGateImmediate()
                goHomeCleanly(uiCtx)
            }
        } else {
            null
        }
        val usingCustom = customRoot != null
        val root: FrameLayout = customRoot ?: buildFullScreenBackdrop(uiCtx) {
            hideGateImmediate()
            goHomeCleanly(uiCtx)
        }

        val card = if (usingCustom) {
            LinearLayout(uiCtx).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
                background = createRoundedDrawable(
                    fill = Color.parseColor("#CC0D111A"),
                    stroke = Color.parseColor("#44FFFFFF"),
                    radiusDp = 24f,
                    strokeDp = 1f
                )
                setPadding(dpPx(uiCtx, 18f), dpPx(uiCtx, 16f), dpPx(uiCtx, 18f), dpPx(uiCtx, 16f))
            }
        } else {
            buildGateCard(uiCtx)
        }
        addAppIdentityHeader(uiCtx, card, decision.packageName, decision.appName, compact = usingCustom)

        card.addView(
            createBadgeView(uiCtx, "DAILY LIMIT REACHED", "#FCA5A5", "#28EF4444"),
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(uiCtx, 12f) }
        )

        val titleTv = TextView(uiCtx).apply {
            text = "The app is blocked"
            setTextColor(Color.parseColor("#FAFAFA"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 21f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        card.addView(titleTv, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dpPx(uiCtx, 10f) })

        val usedText = formatDurationCompact(decision.usedSecondsToday)
        val limitText = formatMinutesCompact(decision.limitMinutes)
        val subTv = TextView(uiCtx).apply {
            text = "${decision.appName} reached your $limitText daily limit ($usedText used today). Resets at midnight."
            setTextColor(Color.parseColor("#9CA3AF"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            gravity = Gravity.CENTER
            setLineSpacing(0f, 1.2f)
        }
        card.addView(subTv, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dpPx(uiCtx, 8f) })

        // Emergency Use Section
        val emergencyBox = LinearLayout(uiCtx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dpPx(uiCtx, 14f), dpPx(uiCtx, 12f), dpPx(uiCtx, 14f), dpPx(uiCtx, 12f))
            background = createRoundedDrawable(
                fill = Color.parseColor("#1D1917"),
                stroke = Color.parseColor("#574325"),
                radiusDp = 16f,
                strokeDp = 1f
            )
        }

        val emergencyTitle = TextView(uiCtx).apply {
            text = "Number of emergency use"
            setTextColor(Color.parseColor("#FDE68A"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        emergencyBox.addView(emergencyTitle)

        val emergencyCountTv = TextView(uiCtx).apply {
            text = "${decision.emergencyUsesRemaining} of ${decision.maxEmergencyUses} left today"
            setTextColor(
                if (decision.emergencyUsesRemaining > 0) Color.parseColor("#FCD34D")
                else Color.parseColor("#F87171")
            )
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        emergencyBox.addView(emergencyCountTv, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dpPx(uiCtx, 3f) })

        if (decision.emergencyUsesRemaining > 0) {
            var confirmVisible = false
            val confirmRow = LinearLayout(uiCtx).apply {
                orientation = LinearLayout.HORIZONTAL
                visibility = View.GONE
            }
            val btnEmergency = TextView(uiCtx).apply {
                text = "Use Emergency Access (${decision.emergencyDurationMinutes} min)"
                setTextColor(Color.parseColor("#FEF3C7"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                minHeight = dpPx(uiCtx, 42f)
                background = createRoundedDrawable(
                    fill = Color.parseColor("#382B16"),
                    stroke = Color.parseColor("#D97706"),
                    radiusDp = 12f,
                    strokeDp = 1f
                )
            }
            btnEmergency.setOnClickListener {
                if (!confirmVisible) {
                    confirmVisible = true
                    btnEmergency.visibility = View.GONE
                    confirmRow.visibility = View.VISIBLE
                }
            }

            val btnCancelEmergency = TextView(uiCtx).apply {
                text = "Cancel"
                setTextColor(Color.parseColor("#D1D5DB"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                minHeight = dpPx(uiCtx, 40f)
                background = createRoundedDrawable(
                    fill = Color.parseColor("#27272A"),
                    stroke = null,
                    radiusDp = 10f,
                    strokeDp = 0f
                )
                setOnClickListener {
                    confirmVisible = false
                    confirmRow.visibility = View.GONE
                    btnEmergency.visibility = View.VISIBLE
                }
            }
            val btnConfirmEmergency = TextView(uiCtx).apply {
                text = "Unlock ${decision.emergencyDurationMinutes}m Now"
                setTextColor(Color.parseColor("#111827"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                minHeight = dpPx(uiCtx, 40f)
                background = createRoundedDrawable(
                    fill = Color.parseColor("#FBBF24"),
                    stroke = null,
                    radiusDp = 10f,
                    strokeDp = 0f
                )
                setOnClickListener {
                    val grantedUntil = AppDailyLimitManager.grantEmergencyPass(uiCtx, decision.packageName)
                    if (grantedUntil > 0L) {
                        hideGateImmediate()
                        evaluateAndApply(uiCtx, decision.packageName, lastEvaluatedClass)
                    }
                }
            }
            confirmRow.addView(btnCancelEmergency, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginEnd = dpPx(uiCtx, 8f)
            })
            confirmRow.addView(btnConfirmEmergency, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1.4f))

            emergencyBox.addView(btnEmergency, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(uiCtx, 10f) })
            emergencyBox.addView(confirmRow, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(uiCtx, 10f) })
        }

        card.addView(emergencyBox, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dpPx(uiCtx, 16f) })

        // Primary Close App Button
        val closeBtn = TextView(uiCtx).apply {
            text = "Close App"
            setTextColor(Color.parseColor("#09090B"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            minHeight = dpPx(uiCtx, 48f)
            background = createRoundedDrawable(
                fill = Color.parseColor("#FAFAFA"),
                stroke = null,
                radiusDp = 14f,
                strokeDp = 0f
            )
            setOnClickListener {
                hideGateImmediate()
                goHomeCleanly(uiCtx)
            }
        }
        card.addView(closeBtn, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dpPx(uiCtx, 16f) })

        // Secondary Edit Limit Button
        val editBtn = TextView(uiCtx).apply {
            text = "Adjust Limit in Areté"
            setTextColor(Color.parseColor("#94A3B8"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(dpPx(uiCtx, 8f), dpPx(uiCtx, 10f), dpPx(uiCtx, 8f), dpPx(uiCtx, 4f))
            setOnClickListener {
                hideGateImmediate()
                openAreteApp(uiCtx)
            }
        }
        card.addView(editBtn, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dpPx(uiCtx, 6f) })

        attachGateCard(
            context = uiCtx,
            wm = wm,
            winType = winType,
            root = root,
            card = card,
            pkg = decision.packageName,
            mode = "blocked",
            useAcc = useAcc,
            usingCustomMedia = usingCustom
        )
    }

    // --- Shared UI Building Helpers ---

    private fun buildFullScreenBackdrop(
        context: Context,
        onBackPressed: () -> Unit
    ): FrameLayout {
        return object : FrameLayout(context) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode == KeyEvent.KEYCODE_BACK) {
                    if (event.action == KeyEvent.ACTION_UP) {
                        onBackPressed()
                    }
                    return true
                }
                return super.dispatchKeyEvent(event)
            }
        }.apply {
            setBackgroundColor(Color.parseColor("#EB090B10"))
            isClickable = true
            isFocusable = true
            isFocusableInTouchMode = true
            setPadding(dpPx(context, 22f), dpPx(context, 42f), dpPx(context, 22f), dpPx(context, 32f))
        }
    }

    private fun buildGateCard(context: Context): LinearLayout {
        return LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = createRoundedDrawable(
                fill = Color.parseColor("#131823"),
                stroke = Color.parseColor("#2A3347"),
                radiusDp = 24f,
                strokeDp = 1f
            )
            setPadding(dpPx(context, 20f), dpPx(context, 22f), dpPx(context, 20f), dpPx(context, 20f))
        }
    }

    private fun addAppIdentityHeader(
        context: Context,
        card: LinearLayout,
        packageName: String,
        appName: String,
        compact: Boolean = false
    ) {
        if (compact) {
            val row = LinearLayout(context).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
            }
            try {
                val drawable = context.packageManager.getApplicationIcon(packageName)
                val iconView = ImageView(context).apply {
                    val sz = dpPx(context, 28f)
                    layoutParams = LinearLayout.LayoutParams(sz, sz).apply {
                        marginEnd = dpPx(context, 8f)
                    }
                    scaleType = ImageView.ScaleType.FIT_CENTER
                    setImageDrawable(drawable)
                }
                row.addView(iconView)
            } catch (_: Throwable) {}
            val appTv = TextView(context).apply {
                text = appName
                setTextColor(Color.parseColor("#E2E8F0"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                typeface = Typeface.DEFAULT_BOLD
            }
            row.addView(appTv)
            card.addView(row)
            return
        }
        val iconView = ImageView(context).apply {
            val sz = dpPx(context, 52f)
            layoutParams = LinearLayout.LayoutParams(sz, sz)
            scaleType = ImageView.ScaleType.FIT_CENTER
        }
        try {
            val drawable = context.packageManager.getApplicationIcon(packageName)
            iconView.setImageDrawable(drawable)
            card.addView(iconView)
        } catch (_: Throwable) {}

        val appTv = TextView(context).apply {
            text = appName
            setTextColor(Color.parseColor("#CBD5E1"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        card.addView(appTv, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dpPx(context, 8f) })
    }

    private fun createBadgeView(
        context: Context,
        label: String,
        textColorHex: String,
        fillColorHex: String
    ): TextView {
        return TextView(context).apply {
            text = label
            setTextColor(Color.parseColor(textColorHex))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 10.5f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.08f
            gravity = Gravity.CENTER
            background = createRoundedDrawable(
                fill = Color.parseColor(fillColorHex),
                stroke = Color.parseColor(textColorHex),
                radiusDp = 999f,
                strokeDp = 0.8f
            )
            setPadding(dpPx(context, 12f), dpPx(context, 5f), dpPx(context, 12f), dpPx(context, 5f))
        }
    }

    private fun attachGateCard(
        context: Context,
        wm: WindowManager,
        winType: Int,
        root: FrameLayout,
        card: LinearLayout,
        pkg: String,
        mode: String,
        useAcc: Boolean,
        usingCustomMedia: Boolean = false
    ) {
        val maxWidth = minOf(
            context.resources.displayMetrics.widthPixels - dpPx(context, 36f),
            dpPx(context, 380f)
        ).coerceAtLeast(dpPx(context, 260f))

        root.addView(card, FrameLayout.LayoutParams(
            maxWidth,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            if (usingCustomMedia) (Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL) else Gravity.CENTER
        ).apply {
            if (usingCustomMedia) {
                bottomMargin = dpPx(context, 28f)
            }
        })

        val layoutParams = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            winType,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.CENTER
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }

        try {
            wm.addView(root, layoutParams)
            gateWm = wm
            gateView = root
            gatePackage = pkg
            gateMode = mode
            gateUsingAccessibilityType = useAcc
            gateUsingCustomMedia = usingCustomMedia
            root.requestFocus()
        } catch (t: Throwable) {
            Log.w(TAG, "Failed to attach ReGain gate overlay for $pkg: ${t.message}")
            (root as? CustomBlockingMediaManager.CustomMediaRootLayout)?.releaseMedia()
            ScreenTimeHelper.onOverlayCoverageEnded()
            hideGateImmediate()
            if (mode == "blocked") {
                goHomeCleanly(context)
            }
        }
    }

    private fun hideGateImmediate() {
        val v = gateView
        val wm = gateWm
        if (v != null) {
            (v as? CustomBlockingMediaManager.CustomMediaRootLayout)?.releaseMedia()
            ScreenTimeHelper.onOverlayCoverageEnded()
        }
        gateView = null
        gateWm = null
        gatePackage = null
        gateMode = null
        gateUsingCustomMedia = false
        if (v != null && wm != null) {
            try {
                if (v.isAttachedToWindow) wm.removeViewImmediate(v) else wm.removeView(v)
            } catch (_: Throwable) {}
        }
    }

    private fun getStatusBarHeightPx(context: Context): Int {
        val resId = context.resources.getIdentifier("status_bar_height", "dimen", "android")
        if (resId > 0) {
            val h = context.resources.getDimensionPixelSize(resId)
            if (h > 0) return h
        }
        return dpPx(context, 32f)
    }

    private fun dpPx(context: Context, dp: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, dp, context.resources.displayMetrics).toInt()

    private fun createRoundedDrawable(
        fill: Int,
        stroke: Int?,
        radiusDp: Float,
        strokeDp: Float
    ): GradientDrawable {
        return GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = radiusDp * ResourcesHelper.density
            setColor(fill)
            if (stroke != null && strokeDp > 0f) {
                setStroke((strokeDp * ResourcesHelper.density).toInt().coerceAtLeast(1), stroke)
            }
        }
    }

    private object ResourcesHelper {
        val density: Float
            get() = android.content.res.Resources.getSystem().displayMetrics.density
    }

    private fun formatClock(seconds: Int): String {
        val safe = seconds.coerceAtLeast(0)
        val m = safe / 60
        val s = safe % 60
        return String.format(Locale.US, "%02d:%02d", m, s)
    }

    private fun formatDurationCompact(seconds: Int): String {
        val safe = seconds.coerceAtLeast(0)
        if (safe < 60) return "${safe}s"
        val mins = safe / 60
        val h = mins / 60
        val remM = mins % 60
        return when {
            h > 0 && remM > 0 -> "${h}h ${remM}m"
            h > 0 -> "${h}h"
            else -> "${mins}m"
        }
    }

    private fun formatMinutesCompact(minutes: Int): String {
        if (minutes <= 0) return "0m"
        val h = minutes / 60
        val m = minutes % 60
        return when {
            h > 0 && m > 0 -> "${h}h ${m}m"
            h > 0 -> "${h}h"
            else -> "${minutes}m"
        }
    }
}
