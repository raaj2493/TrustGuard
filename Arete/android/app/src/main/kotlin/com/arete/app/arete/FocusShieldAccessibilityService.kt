package com.arete.app.arete

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.ActivityOptions
import android.app.KeyguardManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import android.util.TypedValue
import android.view.ContextThemeWrapper
import android.view.Gravity
import android.view.KeyEvent
import android.view.LayoutInflater
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import java.util.Locale
import java.util.concurrent.TimeUnit

class FocusShieldAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "FocusShieldService"
        var isServiceConnected: Boolean = false
            private set
        var instance: FocusShieldAccessibilityService? = null
            private set

        fun isTransientSystemPackage(pkg: String?): Boolean =
            !pkg.isNullOrBlank() && (pkg == "com.arete.app.arete" || SYSTEM_WHITELIST.contains(pkg))

        fun isAccessibilityServiceEnabledInSettings(context: Context): Boolean {
            if (isServiceConnected || instance != null) return true
            val expectedComponentName = android.content.ComponentName(
                context,
                FocusShieldAccessibilityService::class.java
            )
            val enabledServicesSetting = Settings.Secure.getString(
                context.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val colonSplitter = android.text.TextUtils.SimpleStringSplitter(':')
            colonSplitter.setString(enabledServicesSetting)
            while (colonSplitter.hasNext()) {
                val enabledComponent = android.content.ComponentName.unflattenFromString(colonSplitter.next())
                if (enabledComponent != null && enabledComponent == expectedComponentName) {
                    return true
                }
            }
            return false
        }

        // Critical system packages that must never be blocked
        private val SYSTEM_WHITELIST = setOf(
            "com.arete.app.arete",
            "com.android.systemui",
            "com.android.settings",
            "android",
            "com.google.android.packageinstaller",
            "com.android.packageinstaller",
            "com.google.android.permissioncontroller",
            "com.android.permissioncontroller",
            "com.google.android.dialer",
            "com.android.dialer",
            "com.samsung.android.dialer",
            "com.google.android.inputmethod.latin",
            "com.android.inputmethod.latin",
            "com.samsung.android.honeyboard",
            "com.touchtype.swiftkey",
            "com.miui.securityadd",
            "com.miui.securitycenter",
            "com.miui.guardprovider",
            "com.miui.powerkeeper",
            "com.miui.cleanmaster",
            "com.lbe.security.miui"
        )

        // Essential active call / emergency / keyboard packages permitted even during Ultra Lock
        private val ULTRA_ESSENTIAL_PACKAGES = setOf(
            "com.arete.app.arete",
            "com.android.phone",
            "com.android.server.telecom",
            "com.android.incallui",
            "com.google.android.apps.safetyhub",
            "com.google.android.inputmethod.latin",
            "com.android.inputmethod.latin",
            "com.samsung.android.honeyboard",
            "com.touchtype.swiftkey",
            "com.miui.securityinputmethod",
            "com.sohu.inputmethod.sogou.xiaomi",
            "com.emoji.keyboard.touchpal"
        )
    }

    private val cachedLaunchers = mutableSetOf<String>()
    private var lastLauncherRefreshTime = 0L
    private var lastIgContentEventAt = 0L

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var overlayHudHandles: BlockingOverlayCardBuilder.HudHandles? = null
    private var isOverlayShowing = false
    private var overlayUsingCustomMedia = false
    private var currentBlockedPackage: String? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var countdownRunnable: Runnable? = null

    private var ultraLockOverlayView: FrameLayout? = null
    private var ultraLockTitleView: TextView? = null
    private var ultraLockCountdownView: TextView? = null
    private var ultraLockResetDefaultRow: View? = null
    private var ultraLockResetConfirmRow: View? = null
    private var ultraLockCountdownRunnable: Runnable? = null
    private var ultraLockWatchdogActive = false
    private var lastSystemUiGuardAtMs = 0L
    private var lastAreteBounceAtMs = 0L
    private var lastUltraContentGuardAtMs = 0L
    private var activeDailyLimitHit: AppDailyLimitManager.LimitCheckResult? = null
    private var watchedLimitPackage: String? = null
    private var appLimitWatchdogActive = false
    private var activeServiceProfileMode: Int = -1

    private val appLimitWatchdogRunnable = object : Runnable {
        override fun run() {
            val pkg = watchedLimitPackage
            if (!isServiceConnected ||
                pkg.isNullOrBlank() ||
                FocusShieldPreferences.isUltraFocusLockActive(this@FocusShieldAccessibilityService)
            ) {
                appLimitWatchdogActive = false
                watchedLimitPackage = null
                return
            }
            if (PaymentSafetyHelper.shouldSuppressOverlays(pkg, ScreenTimeMonitoringService.currentForegroundClass)) {
                appLimitWatchdogActive = false
                watchedLimitPackage = null
                LiveUsageOverlayController.hideAll(this@FocusShieldAccessibilityService)
                FloatingTimerOverlayService.suppressForPayment(this@FocusShieldAccessibilityService)
                return
            }
            if (!MainActivity.isMainActivityForeground &&
                !isHomeLauncher(pkg) &&
                !SYSTEM_WHITELIST.contains(pkg) &&
                !isBankingOrUpiApp(pkg)
            ) {
                LiveUsageOverlayController.evaluateAndApply(
                    this@FocusShieldAccessibilityService,
                    pkg,
                    ScreenTimeMonitoringService.currentForegroundClass
                )
            }
            mainHandler.postDelayed(this, 1000L)
        }
    }

    private val ultraLockWatchdogRunnable = object : Runnable {
        override fun run() {
            if (!isServiceConnected || !FocusShieldPreferences.isUltraFocusLockActive(this@FocusShieldAccessibilityService)) {
                ultraLockWatchdogActive = false
                hideUltraLockOverlayImmediate()
                if (!FocusShieldPreferences.isAnyAppBlockingActive(this@FocusShieldAccessibilityService)) {
                    hideAccessibilityOverlay()
                }
                return
            }
            enforceCurrentForegroundWindow()
            mainHandler.postDelayed(this, 450L)
        }
    }

    override fun onServiceConnected() {
        try {
            super.onServiceConnected()
            instance = this
            isServiceConnected = true

            // Keep key-event filtering disabled and expose only passive window-state listening outside
            // Instagram & Ultra Focus Lock so UPI/banking/NPCI security checks never get triggered.
            activeServiceProfileMode = -1
            updateServiceProfile(
                ultraLockActive = FocusShieldPreferences.isUltraFocusLockActive(this),
                instagramActive = false,
                paymentSafeMode = PaymentSafetyHelper.isInPaymentCooldown()
            )

            windowManager = getSystemService(Context.WINDOW_SERVICE) as? WindowManager
            refreshLauncherPackages()
            AppDailyLimitManager.ensureAutoLimitsSeeded(this, forceReseed = false)
            if (ScreenTimePreferences.isMonitoringEnabled(this)) {
                ScreenTimeMonitoringService.start(this)
            }
            // If Android or the OEM killed and rebound the service while a
            // blocked app stayed in front, a fresh window event is not
            // guaranteed. Recheck the active window after the connection.
            mainHandler.postDelayed({
                FocusSessionCoordinator.recoverAfterBootOrRestart(this)
                enforceCurrentForegroundWindow()
            }, 350L)
            Log.i(TAG, "Areté Focus Shield Accessibility Service connected successfully.")
        } catch (t: Throwable) {
            Log.e(TAG, "Safe catch in onServiceConnected: ${t.message}", t)
        }
    }

    /**
     * Dynamically adjusts AccessibilityServiceInfo flags & eventTypes:
     * - Mode 0 (Default / Passive): TYPE_WINDOW_STATE_CHANGED only + default flags.
     * - Mode 1 (Payment-Safe): TYPE_WINDOW_STATE_CHANGED only + default flags, zero window-node access.
     * - Mode 2 (Instagram Reels): adds content/scroll events + FLAG_REPORT_VIEW_IDS ONLY while Instagram is active.
     * - Mode 3 (Ultra Pro Max Lock): includes non-important views + view IDs, without key-event filtering.
     */
    private fun updateServiceProfile(
        ultraLockActive: Boolean,
        instagramActive: Boolean = false,
        paymentSafeMode: Boolean = false
    ) {
        val targetMode = when {
            ultraLockActive -> 3
            paymentSafeMode -> 1
            instagramActive -> 2
            else -> 0
        }
        if (activeServiceProfileMode == targetMode) return

        try {
            val info = serviceInfo ?: AccessibilityServiceInfo()
            info.feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            when (targetMode) {
                3 -> {
                    info.eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                        AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED or
                        AccessibilityEvent.TYPE_VIEW_SCROLLED
                    info.flags = AccessibilityServiceInfo.FLAG_INCLUDE_NOT_IMPORTANT_VIEWS or
                        AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS
                    info.notificationTimeout = 50L
                }
                2 -> {
                    info.eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                        AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED or
                        AccessibilityEvent.TYPE_VIEW_SCROLLED
                    info.flags = AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS
                    info.notificationTimeout = 40L
                }
                else -> {
                    // Passive window-transition mode for all normal apps & all UPI/banking flows
                    info.eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
                    info.flags = AccessibilityServiceInfo.DEFAULT
                    info.notificationTimeout = 100L
                }
            }
            serviceInfo = info
            activeServiceProfileMode = targetMode
        } catch (t: Throwable) {
            Log.w(TAG, "Unable to update dynamic AccessibilityServiceInfo flags: ${t.message}")
        }
    }

    fun syncPaymentSafeMode(inPaymentFlow: Boolean) {
        mainHandler.post {
            if (!isServiceConnected) return@post
            val ultraActive = FocusShieldPreferences.isUltraFocusLockActive(this)
            if (!ultraActive) {
                updateServiceProfile(
                    ultraLockActive = false,
                    instagramActive = !inPaymentFlow &&
                        ScreenTimeMonitoringService.currentForegroundPackage == "com.instagram.android",
                    paymentSafeMode = inPaymentFlow
                )
            }
        }
    }

    /** Called by FocusSessionCoordinator whenever Focus state changes between RUNNING, PAUSED, and IDLE. */
    fun syncFocusLockState() {
        mainHandler.post {
            val ultraActive = FocusShieldPreferences.isUltraFocusLockActive(this)
            updateServiceProfile(
                ultraLockActive = ultraActive,
                instagramActive = ScreenTimeMonitoringService.currentForegroundPackage == "com.instagram.android",
                paymentSafeMode = PaymentSafetyHelper.isInPaymentCooldown()
            )
            if (ultraActive) {
                hideAccessibilityOverlayImmediate()
                if (!ultraLockWatchdogActive) {
                    ultraLockWatchdogActive = true
                    mainHandler.post(ultraLockWatchdogRunnable)
                }
                enforceCurrentForegroundWindow()
            } else {
                ultraLockWatchdogActive = false
                mainHandler.removeCallbacks(ultraLockWatchdogRunnable)
                hideUltraLockOverlayImmediate()
                if (!FocusShieldPreferences.isAnyAppBlockingActive(this)) {
                    hideAccessibilityOverlayImmediate()
                } else {
                    enforceCurrentForegroundWindow()
                }
            }
        }
    }

    /** Dismisses block overlays smoothly once MainActivity itself is visible in foreground. */
    fun onAreteForegroundResumed() {
        mainHandler.post {
            hideUltraLockOverlayImmediate()
            hideAccessibilityOverlayImmediate()
            LiveUsageOverlayController.hideAll(this)
        }
    }

    /** Called immediately when user adds, raises, or removes a Today App Daily Limit. */
    fun onAppLimitsChanged() {
        mainHandler.post {
            if (isOverlayShowing && activeDailyLimitHit != null) {
                val pkg = activeDailyLimitHit?.packageName
                if (pkg == null || AppDailyLimitManager.checkAppLimitExceeded(this, pkg) == null) {
                    hideAccessibilityOverlayImmediate()
                }
            }
            LiveUsageOverlayController.recheckNow(this)
            enforceCurrentForegroundWindow()
        }
    }

    /** Called immediately when Areté loses window focus during Ultra Focus (e.g., notification shade pull). */
    fun onMainWindowFocusLost() {
        mainHandler.post {
            if (!FocusShieldPreferences.isUltraFocusLockActive(this)) return@post
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            if (pm?.isInteractive == false || km?.isKeyguardLocked == true) return@post

            enforceCurrentForegroundWindow()
            var root: AccessibilityNodeInfo? = null
            try {
                root = rootInActiveWindow
                if (root?.packageName?.toString() == "com.android.systemui" && detectSystemUiShadeOrRecentsNodes()) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        performGlobalAction(GLOBAL_ACTION_DISMISS_NOTIFICATION_SHADE)
                    } else {
                        performGlobalAction(GLOBAL_ACTION_BACK)
                    }
                }
            } catch (_: Throwable) {
            } finally {
                try { root?.recycle() } catch (_: Throwable) {}
            }
        }
    }

    override fun onKeyEvent(event: KeyEvent?): Boolean {
        return super.onKeyEvent(event)
    }

    override fun onDestroy() {
        try {
            activeServiceProfileMode = -1
            ultraLockWatchdogActive = false
            mainHandler.removeCallbacks(ultraLockWatchdogRunnable)
            stopAppLimitWatchdog()
            hideUltraLockOverlayImmediate()
            hideAccessibilityOverlay()
            LiveUsageOverlayController.hideAll(this)
            if (instance == this) {
                instance = null
            }
            isServiceConnected = false
            InstagramReelTracker.onInstagramClosed(this)
            super.onDestroy()
            Log.i(TAG, "Areté Focus Shield Accessibility Service destroyed.")
        } catch (t: Throwable) {
            Log.e(TAG, "Safe catch in onDestroy: ${t.message}", t)
        }
    }

    override fun onUnbind(intent: Intent?): Boolean {
        activeServiceProfileMode = -1
        if (instance == this) instance = null
        isServiceConnected = false
        ultraLockWatchdogActive = false
        mainHandler.removeCallbacks(ultraLockWatchdogRunnable)
        stopAppLimitWatchdog()
        hideUltraLockOverlayImmediate()
        hideAccessibilityOverlay()
        LiveUsageOverlayController.hideAll(this)
        InstagramReelTracker.onInstagramClosed(this)
        return super.onUnbind(intent)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        try {
            handleAccessibilityEvent(event)
        } catch (t: Throwable) {
            Log.e(TAG, "Safe catch in onAccessibilityEvent: ${t.message}", t)
        }
    }

    private fun enforceCurrentForegroundWindow() {
        var root: AccessibilityNodeInfo? = null
        var event: AccessibilityEvent? = null
        try {
            root = rootInActiveWindow ?: return
            val packageName = root.packageName?.toString()?.takeIf { it.isNotBlank() } ?: return
            event = AccessibilityEvent.obtain(AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED)
            event.packageName = packageName
            handleAccessibilityEvent(event)
        } catch (t: Throwable) {
            Log.w(TAG, "Could not reconcile the foreground app after service reconnect", t)
        } finally {
            event?.recycle()
            root?.recycle()
        }
    }

    private fun handleAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        MotivationalNotificationManager.deliverIfOverdue(this)

        // Ultra Pro Max Full-Device Lock takes priority ONLY while session is RUNNING
        if (FocusShieldPreferences.isUltraFocusLockActive(this)) {
            if (!ultraLockWatchdogActive) {
                ultraLockWatchdogActive = true
                mainHandler.postDelayed(ultraLockWatchdogRunnable, 1000L)
            }
            if (handleUltraFocusEvent(event)) {
                return
            }
        } else if (ultraLockOverlayView != null || ultraLockWatchdogActive) {
            ultraLockWatchdogActive = false
            mainHandler.removeCallbacks(ultraLockWatchdogRunnable)
            hideUltraLockOverlay()
        }

        val eventType = event.eventType
        val eventPkg = event.packageName?.toString()

        // 1. Inspect only Instagram's transient accessibility structure for Reel detection.
        if (eventPkg == "com.instagram.android") {
            if (eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED ||
                eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
                eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED ||
                eventType == AccessibilityEvent.TYPE_VIEW_CLICKED ||
                eventType == AccessibilityEvent.TYPE_VIEW_SELECTED) {
                try {
                    InstagramReelTracker.onInstagramEvent(this, event) { rootInActiveWindow }
                } catch (t: Throwable) {
                    Log.w(TAG, "Could not inspect Instagram's accessibility structure", t)
                }
                if (eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
            }
        } else if (
            eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
            !eventPkg.isNullOrBlank() &&
            !isTransientSystemPackage(eventPkg)
        ) {
            InstagramReelTracker.onInstagramClosed(this)
        }

        if (eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            return
        }

        // Identify foreground package directly from event without allocating nodes
        var foregroundPackage = eventPkg

        // If event packageName is null, skip inspecting rootInActiveWindow during any active
        // UPI/payment cooldown so NPCI/banking windows are never queried by accessibility.
        if (foregroundPackage.isNullOrBlank()) {
            if (PaymentSafetyHelper.isInPaymentCooldown()) {
                return
            }
            var node: AccessibilityNodeInfo? = null
            try {
                node = rootInActiveWindow
                foregroundPackage = node?.packageName?.toString()
            } catch (_: Throwable) {
                // Ignore node query errors
            } finally {
                node?.recycle()
            }
        }

        if (foregroundPackage.isNullOrBlank()) return

        // Update active package for Screen Time Monitoring & Daily App Limit tracking
        val eventCls = event.className?.toString() ?: ""

        // 2. Areté itself (including our own overlay & activities)
        if (foregroundPackage == "com.arete.app.arete") {
            if (MainActivity.isMainActivityForeground) {
                PaymentSafetyHelper.clearPaymentCooldown()
                ScreenTimeMonitoringService.currentForegroundPackage = foregroundPackage
                ScreenTimeMonitoringService.currentForegroundClass = eventCls
                AppDailyLimitManager.onForegroundTransition(this, foregroundPackage)
                stopAppLimitWatchdog()
                LiveUsageOverlayController.hideAll(this)
                updateServiceProfile(ultraLockActive = false, instagramActive = false, paymentSafeMode = false)
            }
            return
        }

        ScreenTimeMonitoringService.currentForegroundPackage = foregroundPackage
        ScreenTimeMonitoringService.currentForegroundClass = eventCls
        AppDailyLimitManager.onForegroundTransition(this, foregroundPackage)

        // 3. UPI, Banking, NPCI PIN & In-App Payment Checkout Flows
        // ALWAYS exempt even during active Focus Shield blocking, immediately switch into passive
        // zero-observation payment-safe mode, and remove every overlay so UPI works normally.
        if (PaymentSafetyHelper.isPaymentOrUpiContext(foregroundPackage, eventCls)) {
            PaymentSafetyHelper.markPaymentInteractionNow()
            updateServiceProfile(ultraLockActive = false, instagramActive = false, paymentSafeMode = true)
            InstagramReelTracker.onInstagramClosed(this)
            stopAppLimitWatchdog()
            hideAccessibilityOverlayImmediate()
            LiveUsageOverlayController.hideAll(this)
            FloatingTimerOverlayService.suppressForPayment(this)
            return
        }

        // 4. Intent Resolver / Chooser / Biometric / System Security Dialogs
        // Clear floating overlays so UPI app picker, OTP autofill, or permission prompts never get obscured.
        if (PaymentSafetyHelper.isSystemChooserOrAuth(foregroundPackage, eventCls)) {
            updateServiceProfile(ultraLockActive = false, instagramActive = false, paymentSafeMode = true)
            InstagramReelTracker.onInstagramClosed(this)
            stopAppLimitWatchdog()
            hideAccessibilityOverlayImmediate()
            LiveUsageOverlayController.hideAll(this)
            FloatingTimerOverlayService.suppressForPayment(this)
            return
        }

        // 5. Critical system packages (status bar, keyboard, MIUI security dialogs)
        if (SYSTEM_WHITELIST.contains(foregroundPackage)) {
            return
        }

        // 6. Home launchers -> user exited to home screen -> dismiss overlays & clear checkout cooldown
        if (isHomeLauncher(foregroundPackage)) {
            PaymentSafetyHelper.clearPaymentCooldown()
            updateServiceProfile(ultraLockActive = false, instagramActive = false, paymentSafeMode = false)
            stopAppLimitWatchdog()
            hideAccessibilityOverlay()
            LiveUsageOverlayController.hideAll(this)
            FloatingTimerOverlayService.restoreAfterPayment(this)
            return
        }

        // If transitioning across payment hops (merchant -> chooser -> UPI -> OTP -> merchant confirmation),
        // keep all overlays suppressed until checkout completes or cooldown expires.
        if (PaymentSafetyHelper.isInPaymentCooldown()) {
            updateServiceProfile(ultraLockActive = false, instagramActive = false, paymentSafeMode = true)
            InstagramReelTracker.onInstagramClosed(this)
            stopAppLimitWatchdog()
            hideAccessibilityOverlayImmediate()
            LiveUsageOverlayController.hideAll(this)
            FloatingTimerOverlayService.suppressForPayment(this)
            return
        }

        updateServiceProfile(
            ultraLockActive = false,
            instagramActive = foregroundPackage == "com.instagram.android",
            paymentSafeMode = false
        )

        // 7. Check if Focus Shield or Always-On App Blocking (without timer) is active
        val isShieldActive = FocusShieldPreferences.isAnyAppBlockingActive(this)
        if (isShieldActive) {
            val blockedPackages = FocusShieldPreferences.getBlockedPackages(this)
            if (blockedPackages.contains(foregroundPackage)) {
                stopAppLimitWatchdog()
                LiveUsageOverlayController.hideAll(this)
                if (isOverlayShowing && currentBlockedPackage == foregroundPackage && activeDailyLimitHit == null) {
                    return
                }
                showAccessibilityOverlay(foregroundPackage)
                return
            }
        }

        // 8. Normal app (not blocked by Focus Shield): dismiss Focus Shield & evaluate ReGain Limits/Pill
        hideAccessibilityOverlay()
        FloatingTimerOverlayService.restoreAfterPayment(this)
        LiveUsageOverlayController.evaluateAndApply(this, foregroundPackage, eventCls)
        val hasLimit = AppDailyLimitManager.getConfiguredLimitMinutes(this, foregroundPackage) > 0
        val pillMode = AppDailyLimitManager.getTopPillMode(this)
        if (hasLimit || pillMode == "all") {
            startAppLimitWatchdog(foregroundPackage)
        } else {
            stopAppLimitWatchdog()
        }
    }

    private fun startAppLimitWatchdog(packageName: String) {
        watchedLimitPackage = packageName
        if (!appLimitWatchdogActive) {
            appLimitWatchdogActive = true
            mainHandler.removeCallbacks(appLimitWatchdogRunnable)
            mainHandler.postDelayed(appLimitWatchdogRunnable, 5000L)
        }
    }

    private fun stopAppLimitWatchdog() {
        appLimitWatchdogActive = false
        watchedLimitPackage = null
        mainHandler.removeCallbacks(appLimitWatchdogRunnable)
    }

    private fun isBankingOrUpiApp(packageName: String): Boolean =
        PaymentSafetyHelper.isBankingOrUpiApp(packageName)

    private fun showAccessibilityOverlay(
        packageName: String,
        dailyLimitHit: AppDailyLimitManager.LimitCheckResult? = null
    ) {
        mainHandler.post {
            try {
                if (windowManager == null) {
                    windowManager = getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                }

                activeDailyLimitHit = dailyLimitHit
                val wantCustom = CustomBlockingMediaManager.shouldUseCustomBlocking(this)
                if (isOverlayShowing && overlayView != null && overlayUsingCustomMedia == wantCustom) {
                    if (currentBlockedPackage != packageName || dailyLimitHit != null) {
                        currentBlockedPackage = packageName
                        if (dailyLimitHit == null) {
                            FocusShieldPreferences.incrementInterruptionCount(this)
                            Log.w(TAG, "Focus Shield active: blocking $packageName")
                        } else {
                            Log.w(TAG, "App Daily Limit reached: blocking $packageName (${dailyLimitHit.limitMinutes}m)")
                        }
                        val handles = overlayHudHandles
                        if (handles != null) {
                            setupHudHandles(handles, dailyLimitHit)
                        }
                    }
                    return@post
                }
                if (isOverlayShowing && overlayView != null) {
                    hideAccessibilityOverlayImmediate()
                }

                currentBlockedPackage = packageName
                if (dailyLimitHit == null) {
                    FocusShieldPreferences.incrementInterruptionCount(this)
                    Log.w(TAG, "Focus Shield active: blocking $packageName")
                } else {
                    Log.w(TAG, "App Daily Limit reached: blocking $packageName (${dailyLimitHit.limitMinutes}m)")
                }

                val customRoot = if (wantCustom) {
                    buildCustomFocusOverlayView(packageName, dailyLimitHit)
                } else {
                    null
                }
                val view: View
                if (customRoot != null) {
                    view = customRoot
                    overlayUsingCustomMedia = true
                } else {
                    view = buildDefaultDarkFocusOverlayView(packageName, dailyLimitHit)
                    overlayUsingCustomMedia = false
                }
                overlayView = view

                val layoutParams = WindowManager.LayoutParams().apply {
                    width = WindowManager.LayoutParams.MATCH_PARENT
                    height = WindowManager.LayoutParams.MATCH_PARENT
                    type = WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY
                    // Keep the full-screen accessibility window touch-modal so
                    // taps cannot fall through to the blocked app underneath.
                    flags = WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                            WindowManager.LayoutParams.FLAG_FULLSCREEN or
                            WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED
                    format = PixelFormat.TRANSLUCENT
                    gravity = Gravity.CENTER
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        layoutInDisplayCutoutMode =
                            WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                    }
                }

                windowManager?.addView(view, layoutParams)
                isOverlayShowing = true
                Log.i(TAG, "Accessibility overlay rendered successfully for $packageName (custom=$overlayUsingCustomMedia)")
            } catch (t: Throwable) {
                Log.e(TAG, "Failed to render accessibility overlay: ${t.message}", t)
                (overlayView as? CustomBlockingMediaManager.CustomMediaRootLayout)?.releaseMedia()
                isOverlayShowing = false
                overlayUsingCustomMedia = false
                currentBlockedPackage = null
                activeDailyLimitHit = null
                performGlobalAction(GLOBAL_ACTION_HOME)
                if (dailyLimitHit == null) {
                    launchInterruptionScreen(packageName)
                }
            }
        }
    }

    private fun buildCustomFocusOverlayView(
        packageName: String,
        dailyLimitHit: AppDailyLimitManager.LimitCheckResult?
    ): CustomBlockingMediaManager.CustomMediaRootLayout? {
        val root = CustomBlockingMediaManager.buildCustomBlockingRoot(this) {
            hideAccessibilityOverlay()
            performGlobalAction(GLOBAL_ACTION_HOME)
        } ?: return null

        val handles = BlockingOverlayCardBuilder.buildMinimalHud(this)
        overlayHudHandles = handles
        BlockingOverlayCardBuilder.attachMinimalHudToStack(this, root, handles.hudView)
        setupHudHandles(handles, dailyLimitHit)
        return root
    }

    private fun buildDefaultDarkFocusOverlayView(
        packageName: String,
        dailyLimitHit: AppDailyLimitManager.LimitCheckResult?
    ): FrameLayout {
        val root = FrameLayout(this).apply {
            setBackgroundColor(BlockingOverlayCardBuilder.CANVAS_DARK)
            isClickable = true
            isFocusable = true
        }
        val handles = BlockingOverlayCardBuilder.buildMinimalHud(this)
        overlayHudHandles = handles
        BlockingOverlayCardBuilder.attachMinimalHudToStack(this, root, handles.hudView)
        setupHudHandles(handles, dailyLimitHit)
        return root
    }

    private fun hideAccessibilityOverlay() {
        mainHandler.post { hideAccessibilityOverlayImmediate() }
    }

    private fun hideAccessibilityOverlayImmediate() {
        try {
            countdownRunnable?.let { mainHandler.removeCallbacks(it) }
            (overlayView as? CustomBlockingMediaManager.CustomMediaRootLayout)?.releaseMedia()
            if (isOverlayShowing && overlayView != null) {
                windowManager?.removeView(overlayView)
                Log.i(TAG, "Accessibility overlay dismissed")
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Error removing accessibility overlay: ${t.message}")
        } finally {
            overlayView = null
            overlayHudHandles = null
            isOverlayShowing = false
            overlayUsingCustomMedia = false
            currentBlockedPackage = null
            activeDailyLimitHit = null
        }
    }

    private fun setupHudHandles(
        handles: BlockingOverlayCardBuilder.HudHandles,
        dailyLimitHit: AppDailyLimitManager.LimitCheckResult? = null
    ) {
        if (dailyLimitHit != null) {
            countdownRunnable?.let { mainHandler.removeCallbacks(it) }
            val usedMin = (dailyLimitHit.usedSeconds / 60).coerceAtLeast(dailyLimitHit.limitMinutes)
            handles.tvEyebrow.text = "DAILY LIMIT REACHED"
            handles.tvCountdown.text = "${usedMin}m / ${dailyLimitHit.limitMinutes}m"
            return
        }

        handles.tvEyebrow.text = "FOCUS REMAINING"
        startOverlayCountdown(handles.tvCountdown)
    }

    private fun startOverlayCountdown(tvCountdown: TextView) {
        countdownRunnable?.let { mainHandler.removeCallbacks(it) }
        countdownRunnable = object : Runnable {
            override fun run() {
                if (!FocusShieldPreferences.isShieldActive(this@FocusShieldAccessibilityService)) {
                    tvCountdown.text = "00:00"
                    hideAccessibilityOverlay()
                    return
                }
                val endTimeMs = FocusShieldPreferences.getEndTimeMs(this@FocusShieldAccessibilityService)
                if (endTimeMs <= 0L) {
                    tvCountdown.text = "--:--"
                    return
                }

                val now = System.currentTimeMillis()
                val remainingMs = endTimeMs - now

                if (remainingMs <= 0) {
                    tvCountdown.text = "00:00"
                    hideAccessibilityOverlay()
                    return
                }

                val minutes = TimeUnit.MILLISECONDS.toMinutes(remainingMs)
                val seconds = TimeUnit.MILLISECONDS.toSeconds(remainingMs) % 60
                tvCountdown.text = String.format(Locale.getDefault(), "%02d:%02d", minutes, seconds)
                mainHandler.postDelayed(this, 1000)
            }
        }
        mainHandler.post(countdownRunnable!!)
    }

    private fun launchInterruptionScreen(foregroundPackage: String) {
        val intent = Intent(this, FocusShieldInterruptionActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
            putExtra(FocusShieldInterruptionActivity.EXTRA_PACKAGE_NAME, foregroundPackage)
            putExtra(FocusShieldInterruptionActivity.EXTRA_SESSION_LABEL, FocusShieldPreferences.getSessionLabel(this@FocusShieldAccessibilityService))
            putExtra(FocusShieldInterruptionActivity.EXTRA_END_TIME_MS, FocusShieldPreferences.getEndTimeMs(this@FocusShieldAccessibilityService))
            putExtra(FocusShieldInterruptionActivity.EXTRA_STRICT_MODE, FocusShieldPreferences.isStrictMode(this@FocusShieldAccessibilityService))
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) { // API 34+
                val options = ActivityOptions.makeBasic()
                try {
                    val method = ActivityOptions::class.java.getMethod(
                        "setPendingIntentBackgroundActivityStartMode",
                        Int::class.javaPrimitiveType
                    )
                    method.invoke(options, 1) // MODE_BACKGROUND_ACTIVITY_START_ALLOWED
                } catch (_: Throwable) {}

                val pendingIntent = PendingIntent.getActivity(
                    this,
                    (System.currentTimeMillis() % 10000).toInt(),
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    options.toBundle()
                )
                pendingIntent.send()
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) { // Android 10 to 13 (API 29-33)
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
                val pendingIntent = PendingIntent.getActivity(
                    this,
                    (System.currentTimeMillis() % 10000).toInt(),
                    intent,
                    flags
                )
                try {
                    pendingIntent.send()
                } catch (_: Throwable) {
                    startActivity(intent)
                }
            } else { // Android 9 (API 28) and below
                startActivity(intent)
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Failed to launch InterruptionActivity: ${t.message}", t)
        }
    }

    override fun onInterrupt() {
        Log.i(TAG, "Areté Focus Shield interrupted.")
    }

    private fun isHomeLauncher(packageName: String): Boolean {
        val now = System.currentTimeMillis()
        if (cachedLaunchers.isEmpty() || (now - lastLauncherRefreshTime) > 60000L) {
            refreshLauncherPackages()
            lastLauncherRefreshTime = now
        }
        return cachedLaunchers.contains(packageName)
    }

    private fun refreshLauncherPackages() {
        try {
            cachedLaunchers.clear()
            // Known default & OEM launcher packages
            cachedLaunchers.addAll(listOf(
                "com.google.android.apps.nexuslauncher",
                "com.android.launcher3",
                "com.sec.android.app.launcher",
                "com.miui.home",
                "com.mi.android.globallauncher",
                "com.huawei.android.launcher",
                "com.oppo.launcher",
                "com.coloros.launcher",
                "com.oneplus.launcher",
                "com.vivo.launcher",
                "com.bbk.launcher2",
                "com.transsion.hilauncher",
                "com.teslacoilsw.launcher",
                "bitpit.launcher",
                "ch.deletescape.lawnchair.plah"
            ))

            val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0L))
            } else {
                @Suppress("DEPRECATION")
                packageManager.queryIntentActivities(intent, 0)
            }

            for (info in resolveInfos) {
                info.activityInfo?.packageName?.let { cachedLaunchers.add(it) }
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Error refreshing launcher packages: ${t.message}")
        }
    }

    // -----------------------------------------------------------------------------------------
    // Ultra Pro Max Full-Device Focus Lock Engine (Accessibility + Shade/Recents + Watchdog)
    // -----------------------------------------------------------------------------------------

    private fun handleUltraFocusEvent(event: AccessibilityEvent): Boolean {
        if (!FocusShieldPreferences.isUltraFocusLockActive(this)) {
            hideUltraLockOverlay()
            return false
        }

        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val isAwakeAndUnlocked = (pm?.isInteractive != false) && (km?.isKeyguardLocked != true)
        if (!isAwakeAndUnlocked) {
            // Keep keyguard/PIN/biometric lock screen & emergency calls clear
            hideUltraLockOverlay()
            return true
        }

        val eventType = event.eventType
        var foregroundPackage = event.packageName?.toString()
        if (foregroundPackage.isNullOrBlank()) {
            var root: AccessibilityNodeInfo? = null
            try {
                root = rootInActiveWindow
                foregroundPackage = root?.packageName?.toString()
            } catch (_: Throwable) {
            } finally {
                root?.recycle()
            }
        }
        if (foregroundPackage.isNullOrBlank()) return true

        ScreenTimeMonitoringService.currentForegroundPackage = foregroundPackage

        if (foregroundPackage == "com.arete.app.arete") {
            if (MainActivity.isMainActivityForeground) {
                hideUltraLockOverlay()
            }
            return true
        }

        if (isUltraEssentialPackage(foregroundPackage)) {
            return true
        }

        if (foregroundPackage == "com.android.systemui") {
            handleSystemUiDuringUltraLock(event)
            return true
        }

        val now = System.currentTimeMillis()
        if (eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
            eventType != AccessibilityEvent.TYPE_VIEW_CLICKED
        ) {
            if (now - lastUltraContentGuardAtMs < 220L) {
                return true
            }
            lastUltraContentGuardAtMs = now
        }

        if (!FocusShieldPreferences.shouldThrottleInterruption(this, foregroundPackage)) {
            FocusShieldPreferences.incrementInterruptionCount(this)
        }
        showUltraLockOverlay(foregroundPackage)
        bringAreteFocusToFront(debounced = true)
        return true
    }

    private fun handleSystemUiDuringUltraLock(event: AccessibilityEvent) {
        val cls = event.className?.toString()?.lowercase(Locale.ROOT) ?: ""
        if (cls.contains("volume") || cls.contains("globalactions") || cls.contains("power") || cls.contains("keyguard")) {
            return
        }

        val now = System.currentTimeMillis()
        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED &&
            (now - lastSystemUiGuardAtMs) < 220L
        ) {
            return
        }

        val isShadeOrRecentsClass = cls.contains("notification") ||
            cls.contains("shade") ||
            cls.contains("quicksettings") ||
            cls.contains("qs") ||
            cls.contains("control") ||
            cls.contains("statusbar") ||
            cls.contains("panel") ||
            cls.contains("recent") ||
            cls.contains("overview") ||
            cls.contains("taskview")

        val hasShadeOrRecents = isShadeOrRecentsClass || detectSystemUiShadeOrRecentsNodes()
        if (!hasShadeOrRecents) return

        lastSystemUiGuardAtMs = now
        if (cls.contains("recent") || cls.contains("overview") || cls.contains("taskview")) {
            showUltraLockOverlay("Recent Apps")
            performGlobalAction(GLOBAL_ACTION_BACK)
            bringAreteFocusToFront(debounced = true)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            performGlobalAction(GLOBAL_ACTION_DISMISS_NOTIFICATION_SHADE)
        } else {
            performGlobalAction(GLOBAL_ACTION_BACK)
        }
        if (!MainActivity.isMainActivityForeground) {
            showUltraLockOverlay("System Navigation")
            bringAreteFocusToFront(debounced = true)
        }
    }

    private fun detectSystemUiShadeOrRecentsNodes(): Boolean {
        var root: AccessibilityNodeInfo? = null
        try {
            root = rootInActiveWindow ?: return false
            if (root.packageName?.toString() != "com.android.systemui") return false
            val targetIds = listOf(
                "com.android.systemui:id/notification_panel",
                "com.android.systemui:id/notification_stack_scroller",
                "com.android.systemui:id/notification_container_parent",
                "com.android.systemui:id/qs_frame",
                "com.android.systemui:id/qs_container",
                "com.android.systemui:id/quick_settings_panel",
                "com.android.systemui:id/control_center",
                "com.android.systemui:id/miui_notification_panel",
                "com.android.systemui:id/recents_view"
            )
            for (viewId in targetIds) {
                val nodes = root.findAccessibilityNodeInfosByViewId(viewId)
                val visible = nodes?.isNotEmpty() == true
                nodes?.forEach { try { it.recycle() } catch (_: Throwable) {} }
                if (visible) return true
            }
        } catch (_: Throwable) {
        } finally {
            try { root?.recycle() } catch (_: Throwable) {}
        }
        return false
    }

    private fun isUltraEssentialPackage(pkg: String): Boolean {
        if (ULTRA_ESSENTIAL_PACKAGES.contains(pkg)) return true
        val lower = pkg.lowercase(Locale.ROOT)
        if (lower.contains("inputmethod") || lower.contains("keyboard")) return true
        if (lower.contains("incallui") || lower.contains("emergency")) return true
        return try {
            val defaultIme = Settings.Secure.getString(contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)
            !defaultIme.isNullOrBlank() && defaultIme.startsWith("$pkg/")
        } catch (_: Throwable) {
            false
        }
    }

    private fun showUltraLockOverlay(blockedTarget: String) {
        mainHandler.post {
            if (!FocusShieldPreferences.isUltraFocusLockActive(this)) {
                hideUltraLockOverlayImmediate()
                return@post
            }
            if (blockedTarget == "com.arete.app.arete" && MainActivity.isMainActivityForeground) {
                hideUltraLockOverlayImmediate()
                return@post
            }

            val label = resolveTargetDisplayLabel(blockedTarget)
            val existing = ultraLockOverlayView
            if (existing != null && existing.isAttachedToWindow && existing.windowToken != null) {
                ultraLockTitleView?.text = "Locked: $label"
                existing.visibility = View.VISIBLE
                return@post
            }
            if (existing != null) {
                hideUltraLockOverlayImmediate()
            }

            if (windowManager == null) {
                windowManager = getSystemService(Context.WINDOW_SERVICE) as? WindowManager
            }
            val wm = windowManager ?: return@post

            val layoutParams = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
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

            val customRoot = CustomBlockingMediaManager.buildCustomBlockingRoot(this) {
                bringAreteFocusToFront(debounced = false)
            }
            val root: FrameLayout = customRoot ?: object : FrameLayout(this) {
                override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                    if (event.keyCode == KeyEvent.KEYCODE_BACK) {
                        if (event.action == KeyEvent.ACTION_UP) {
                            bringAreteFocusToFront(debounced = false)
                        }
                        return true
                    }
                    return super.dispatchKeyEvent(event)
                }
            }.apply {
                setBackgroundColor(Color.parseColor("#F5090B10"))
                isClickable = true
                isFocusable = true
                isFocusableInTouchMode = true
                setPadding(dpPx(24f), dpPx(48f), dpPx(24f), dpPx(32f))
            }

            val maxCardWidth = minOf(
                resources.displayMetrics.widthPixels - dpPx(40f),
                dpPx(390f)
            ).coerceAtLeast(dpPx(260f))

            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
                background = createUltraDrawable(
                    fill = Color.parseColor("#13161E"),
                    stroke = Color.parseColor("#2B3140"),
                    radiusDp = 24f,
                    strokeDp = 1f
                )
                setPadding(dpPx(22f), dpPx(24f), dpPx(22f), dpPx(22f))
            }

            val badge = TextView(this).apply {
                text = "ULTRA PRO MAX FOCUS • LOCKED"
                setTextColor(Color.parseColor("#FCA5A5"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 10.5f)
                typeface = Typeface.DEFAULT_BOLD
                letterSpacing = 0.08f
                gravity = Gravity.CENTER
                background = createUltraDrawable(
                    fill = Color.parseColor("#24EF4444"),
                    stroke = Color.parseColor("#55EF4444"),
                    radiusDp = 999f,
                    strokeDp = 1f
                )
                setPadding(dpPx(14f), dpPx(6f), dpPx(14f), dpPx(6f))
            }
            card.addView(badge, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ))

            val title = TextView(this).apply {
                text = "Locked: $label"
                setTextColor(Color.parseColor("#FAFAFA"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
            }
            ultraLockTitleView = title
            card.addView(title, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(14f) })

            val body = TextView(this).apply {
                text = "Full-device focus lock is active. Apps, Home, Recents, notifications, and external links stay blocked until completion."
                setTextColor(Color.parseColor("#9CA3AF"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                setLineSpacing(0f, 1.25f)
                gravity = Gravity.CENTER
            }
            card.addView(body, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(8f) })

            val countdown = TextView(this).apply {
                text = formatUltraRemainingLabel()
                setTextColor(Color.parseColor("#A7F3D0"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 26f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                background = createUltraDrawable(
                    fill = Color.parseColor("#181D27"),
                    stroke = Color.parseColor("#2D3548"),
                    radiusDp = 16f,
                    strokeDp = 1f
                )
                setPadding(dpPx(16f), dpPx(14f), dpPx(16f), dpPx(14f))
            }
            ultraLockCountdownView = countdown
            card.addView(countdown, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(16f) })

            val btnReturn = TextView(this).apply {
                text = "Return to Areté Focus"
                setTextColor(Color.parseColor("#09090B"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                minHeight = dpPx(48f)
                background = createUltraDrawable(
                    fill = Color.parseColor("#FAFAFA"),
                    stroke = null,
                    radiusDp = 14f,
                    strokeDp = 0f
                )
                setOnClickListener {
                    bringAreteFocusToFront(debounced = false)
                }
            }
            card.addView(btnReturn, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(18f) })

            val btnPause = TextView(this).apply {
                text = "Emergency Pause (Unlock Phone)"
                setTextColor(Color.parseColor("#FDE68A"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                minHeight = dpPx(46f)
                background = createUltraDrawable(
                    fill = Color.parseColor("#242016"),
                    stroke = Color.parseColor("#785C1E"),
                    radiusDp = 14f,
                    strokeDp = 1f
                )
                setOnClickListener {
                    FocusSessionCoordinator.pauseSession(this@FocusShieldAccessibilityService)
                }
            }
            card.addView(btnPause, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(10f) })

            // Emergency Reset Row + Inline 2-step confirmation inside the Accessibility Lock Overlay
            val resetDefaultRow = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                visibility = View.VISIBLE
            }
            val btnResetPrompt = TextView(this).apply {
                text = "End Session (Reset)"
                setTextColor(Color.parseColor("#F87171"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                minHeight = dpPx(42f)
                background = createUltraDrawable(
                    fill = Color.parseColor("#1B1418"),
                    stroke = Color.parseColor("#4C232A"),
                    radiusDp = 12f,
                    strokeDp = 1f
                )
                setOnClickListener {
                    ultraLockResetDefaultRow?.visibility = View.GONE
                    ultraLockResetConfirmRow?.visibility = View.VISIBLE
                }
            }
            resetDefaultRow.addView(btnResetPrompt, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ))
            ultraLockResetDefaultRow = resetDefaultRow

            val resetConfirmRow = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                visibility = View.GONE
                background = createUltraDrawable(
                    fill = Color.parseColor("#241418"),
                    stroke = Color.parseColor("#7F1D1D"),
                    radiusDp = 14f,
                    strokeDp = 1f
                )
                setPadding(dpPx(12f), dpPx(12f), dpPx(12f), dpPx(12f))
            }
            val confirmPromptText = TextView(this).apply {
                text = "Confirm stopping focus session and releasing all locks?"
                setTextColor(Color.parseColor("#FECACA"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                gravity = Gravity.CENTER
            }
            resetConfirmRow.addView(confirmPromptText)

            val confirmButtonsRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
            }
            val btnCancelReset = TextView(this).apply {
                text = "Cancel"
                setTextColor(Color.parseColor("#D1D5DB"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                minHeight = dpPx(40f)
                background = createUltraDrawable(
                    fill = Color.parseColor("#232734"),
                    stroke = null,
                    radiusDp = 10f,
                    strokeDp = 0f
                )
                setOnClickListener {
                    ultraLockResetConfirmRow?.visibility = View.GONE
                    ultraLockResetDefaultRow?.visibility = View.VISIBLE
                }
            }
            val btnConfirmReset = TextView(this).apply {
                text = "Yes, End & Unlock"
                setTextColor(Color.parseColor("#FFFFFF"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                minHeight = dpPx(40f)
                background = createUltraDrawable(
                    fill = Color.parseColor("#DC2626"),
                    stroke = null,
                    radiusDp = 10f,
                    strokeDp = 0f
                )
                setOnClickListener {
                    FocusSessionCoordinator.resetSession(this@FocusShieldAccessibilityService)
                }
            }
            confirmButtonsRow.addView(btnCancelReset, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginEnd = dpPx(8f)
            })
            confirmButtonsRow.addView(btnConfirmReset, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1.3f))
            resetConfirmRow.addView(confirmButtonsRow, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(10f) })
            ultraLockResetConfirmRow = resetConfirmRow

            card.addView(resetDefaultRow, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(10f) })
            card.addView(resetConfirmRow, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dpPx(10f) })

            root.addView(card, FrameLayout.LayoutParams(
                maxCardWidth,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                if (customRoot != null) (Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL) else Gravity.CENTER
            ).apply {
                if (customRoot != null) {
                    bottomMargin = dpPx(28f)
                }
            })

            try {
                wm.addView(root, layoutParams)
                ultraLockOverlayView = root
                root.requestFocus()
                startUltraOverlayCountdown()
            } catch (t: Throwable) {
                (root as? CustomBlockingMediaManager.CustomMediaRootLayout)?.releaseMedia()
                Log.w(TAG, "Unable to attach Ultra Lock overlay: ${t.message}")
            }
        }
    }

    private fun hideUltraLockOverlay() {
        mainHandler.post { hideUltraLockOverlayImmediate() }
    }

    private fun hideUltraLockOverlayImmediate() {
        ultraLockCountdownRunnable?.let { mainHandler.removeCallbacks(it) }
        ultraLockCountdownRunnable = null
        val view = ultraLockOverlayView
        (view as? CustomBlockingMediaManager.CustomMediaRootLayout)?.releaseMedia()
        ultraLockOverlayView = null
        ultraLockTitleView = null
        ultraLockCountdownView = null
        ultraLockResetDefaultRow = null
        ultraLockResetConfirmRow = null
        if (view != null) {
            try {
                if (view.isAttachedToWindow) {
                    windowManager?.removeViewImmediate(view)
                } else {
                    windowManager?.removeView(view)
                }
            } catch (_: Throwable) {
            }
        }
    }

    private fun startUltraOverlayCountdown() {
        ultraLockCountdownRunnable?.let { mainHandler.removeCallbacks(it) }
        val ticker = object : Runnable {
            override fun run() {
                if (ultraLockOverlayView == null || !FocusShieldPreferences.isUltraFocusLockActive(this@FocusShieldAccessibilityService)) {
                    if (!FocusShieldPreferences.isUltraFocusLockActive(this@FocusShieldAccessibilityService)) {
                        hideUltraLockOverlayImmediate()
                    }
                    return
                }
                val remainingMs = FocusShieldPreferences.getRemainingMs(this@FocusShieldAccessibilityService)
                if (remainingMs <= 0L) {
                    FocusSessionCoordinator.completeSessionNaturally(this@FocusShieldAccessibilityService)
                    hideUltraLockOverlayImmediate()
                    return
                }
                ultraLockCountdownView?.text = formatUltraRemainingLabel()
                mainHandler.postDelayed(this, 1000L)
            }
        }
        ultraLockCountdownRunnable = ticker
        mainHandler.post(ticker)
    }

    private fun formatUltraRemainingLabel(): String {
        val remainingMs = FocusShieldPreferences.getRemainingMs(this)
        val totalSec = ((remainingMs + 999L) / 1000L).coerceAtLeast(0L)
        val mins = totalSec / 60L
        val secs = totalSec % 60L
        return String.format(Locale.getDefault(), "%02d:%02d remaining", mins, secs)
    }

    private fun resolveTargetDisplayLabel(pkgOrLabel: String): String {
        if (pkgOrLabel == "Home Screen" || pkgOrLabel == "Recent Apps" || pkgOrLabel == "System Navigation") {
            return pkgOrLabel
        }
        if (isHomeLauncher(pkgOrLabel)) {
            return "Home Screen"
        }
        return try {
            val info = packageManager.getApplicationInfo(pkgOrLabel, 0)
            packageManager.getApplicationLabel(info).toString()
        } catch (_: Throwable) {
            pkgOrLabel
        }
    }

    private fun bringAreteFocusToFront(debounced: Boolean) {
        val now = System.currentTimeMillis()
        if (debounced && (now - lastAreteBounceAtMs) < 950L) return
        lastAreteBounceAtMs = now

        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("action", "open_focus_tab")
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val options = ActivityOptions.makeBasic()
                try {
                    val m = ActivityOptions::class.java.getMethod(
                        "setPendingIntentBackgroundActivityStartMode",
                        Int::class.javaPrimitiveType
                    )
                    m.invoke(options, 1)
                } catch (_: Throwable) {}
                PendingIntent.getActivity(
                    this,
                    9055,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    options.toBundle()
                ).send()
            } else {
                startActivity(intent)
            }
        } catch (_: Throwable) {
            try {
                startActivity(intent)
            } catch (_: Throwable) {}
        }
    }

    private fun dpPx(dp: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, dp, resources.displayMetrics).toInt()

    private fun createUltraDrawable(fill: Int, stroke: Int?, radiusDp: Float, strokeDp: Float): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dpPx(radiusDp).toFloat()
            setColor(fill)
            if (stroke != null && strokeDp > 0f) {
                setStroke(dpPx(strokeDp), stroke)
            }
        }
}
