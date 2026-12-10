package com.arete.app.arete

import android.app.AlarmManager
import android.app.ActivityManager
import android.app.AppOpsManager
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.app.KeyguardManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import android.text.TextUtils
import android.util.Rational
import android.view.KeyEvent
import android.window.OnBackInvokedCallback
import android.window.OnBackInvokedDispatcher
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.Calendar

class MainActivity : FlutterActivity() {

    companion object {
        var pipMethodChannel: MethodChannel? = null
        var focusShieldMethodChannel: MethodChannel? = null

        @Volatile
        var isMainActivityForeground: Boolean = false
            private set

        @Volatile
        private var activeInstance: MainActivity? = null

        private val mainThreadHandler = Handler(Looper.getMainLooper())

        fun sendTimerAction(action: String) {
            pipMethodChannel?.invokeMethod("onOverlayAction", action)
        }

        fun sendOverlayOpacityChanged(opacity: Double) {
            mainThreadHandler.post {
                try {
                    pipMethodChannel?.invokeMethod("onOverlayOpacityChanged", opacity)
                } catch (_: Throwable) {}
            }
        }

        fun notifyNativeFocusStateChanged(snapshot: Map<String, Any>) {
            mainThreadHandler.post {
                try {
                    activeInstance?.updateBackLockState()
                    focusShieldMethodChannel?.invokeMethod("onNativeSessionStateChanged", snapshot)
                } catch (_: Throwable) {}
            }
        }

        fun engageDeviceOwnerLockTaskIfForeground() {
            val activity = activeInstance ?: return
            if (!isMainActivityForeground) return
            mainThreadHandler.post {
                try {
                    if (!FocusShieldPreferences.isUltraFocusLockActive(activity)) return@post
                    if (!FocusSessionCoordinator.isLockTaskPermitted(activity)) return@post
                    val am = activity.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return@post
                    if (am.lockTaskModeState == ActivityManager.LOCK_TASK_MODE_NONE) {
                        activity.startLockTask()
                        activity.ultraFocusLockTaskRequested = true
                    }
                } catch (_: Throwable) {}
            }
        }

        fun releaseLockTaskSafely() {
            val activity = activeInstance ?: return
            mainThreadHandler.post {
                try {
                    activity.ultraFocusLockTaskRequested = false
                    activity.ultraFocusHandler.removeCallbacks(activity.ultraFocusPoll)
                    activity.ultraFocusRequestResult?.success(false)
                    activity.ultraFocusRequestResult = null
                    val am = activity.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return@post
                    if (am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE) {
                        activity.stopLockTask()
                    }
                } catch (_: Throwable) {}
            }
        }
    }

    private val FOCUS_SHIELD_CHANNEL = "com.arete.app/focus_shield"
    private val NOTIFICATIONS_CHANNEL = "com.arete.app/notifications_and_screentime"
    private val PIP_CHANNEL = "com.arete.app/pip"
    private val coroutineScope = CoroutineScope(Dispatchers.Main)

    private var initialAction: String? = null
    private var initialDurationMinutes: Int = 25
    private var isTimerRunning = false
    private var currentRemainingSeconds = 25 * 60
    private var currentTotalSeconds = 25 * 60
    private var currentIsBreak = false
    private var autoEnterOverlayEnabled = false
    private val ultraFocusHandler = Handler(Looper.getMainLooper())
    private var ultraFocusRequestResult: MethodChannel.Result? = null
    private var ultraFocusPollAttempts = 0
    private var ultraFocusLockTaskRequested = false
    private val ultraFocusPoll = object : Runnable {
        override fun run() {
            val mode = (getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).lockTaskModeState
            if (mode != ActivityManager.LOCK_TASK_MODE_NONE) {
                ultraFocusLockTaskRequested = true
                ultraFocusRequestResult?.success(true)
                ultraFocusRequestResult = null
            } else if (++ultraFocusPollAttempts >= 80) {
                ultraFocusRequestResult?.success(false)
                ultraFocusRequestResult = null
            } else {
                ultraFocusHandler.postDelayed(this, 250L)
            }
        }
    }

    private var ultraBackCallback: Any? = null
    private var pendingCustomMediaResult: MethodChannel.Result? = null
    private var pendingCustomMediaType: String = CustomBlockingMediaManager.TYPE_PHOTO

    private val REQUEST_PICK_CUSTOM_PHOTO = 9411
    private val REQUEST_PICK_CUSTOM_VIDEO = 9412

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        activeInstance = this
        AreteNotificationHelper.initNotificationChannels(this)
        handleIntent(intent)
        MotivationalNotificationManager.ensureScheduled(this)
        updateBackLockState()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
        InstagramReelTracker.dismissReelsBlockedOverlay()
        FocusShieldAccessibilityService.instance?.onAreteForegroundResumed()
        updateBackLockState()
    }

    fun updateBackLockState() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                val shouldLock = FocusShieldPreferences.isUltraFocusLockActive(this)
                if (shouldLock && ultraBackCallback == null) {
                    val cb = OnBackInvokedCallback { /* Consumed while Ultra Focus RUNNING */ }
                    onBackInvokedDispatcher.registerOnBackInvokedCallback(
                        OnBackInvokedDispatcher.PRIORITY_OVERLAY,
                        cb
                    )
                    ultraBackCallback = cb
                } else if (!shouldLock && ultraBackCallback != null) {
                    val cb = ultraBackCallback as? OnBackInvokedCallback
                    if (cb != null) {
                        onBackInvokedDispatcher.unregisterOnBackInvokedCallback(cb)
                    }
                    ultraBackCallback = null
                }
            } catch (_: Throwable) {}
        }
    }

    private fun requestUltraFocusLockTask(result: MethodChannel.Result) {
        val activityManager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        if (activityManager.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE) {
            try {
                startLockTask()
                ultraFocusLockTaskRequested = true
                result.success(true)
            } catch (e: Exception) {
                result.success(false)
            }
            return
        }
        if (ultraFocusRequestResult != null) {
            result.error("ULTRA_FOCUS_PENDING", "Screen pinning request is already waiting for confirmation.", null)
            return
        }

        ultraFocusRequestResult = result
        ultraFocusPollAttempts = 0
        try {
            // For a regular consumer app Android presents its user-controlled
            // screen-pinning confirmation. Device-owner kiosk mode is not
            // silently enabled or assumed here.
            startLockTask()
            ultraFocusHandler.postDelayed(ultraFocusPoll, 250L)
        } catch (e: Exception) {
            ultraFocusRequestResult = null
            result.success(false)
        }
    }

    private fun handleIntent(intent: Intent?) {
        if (intent == null) return
        val action = intent.getStringExtra("action")
        if (action != null) {
            if (action == "open_focus_tab") {
                initialAction = "open_focus_view"
                sendTimerAction("open_focus_view")
                return
            }
            if (action == "open_motivation_view") {
                if (FocusShieldPreferences.isUltraFocusLockActive(this)) {
                    initialAction = "open_focus_view"
                    sendTimerAction("open_focus_view")
                } else {
                    initialAction = "open_motivation_view"
                    sendTimerAction("open_motivation_view")
                }
                return
            }
            initialAction = action
            initialDurationMinutes = intent.getIntExtra("duration_minutes", 25)
            sendTimerAction(action)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 1. Focus Shield Channel
        val shieldChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FOCUS_SHIELD_CHANNEL)
        focusShieldMethodChannel = shieldChannel
        shieldChannel.setMethodCallHandler { call, result ->
                when (call.method) {
                "isAccessibilityServiceEnabled" -> {
                    result.success(isAccessibilityServiceEnabled(this))
                }

                "openAccessibilitySettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SETTINGS_ERROR", e.localizedMessage, null)
                    }
                }

                "startUltraFocusMode" -> {
                    val requestOsPin = call.argument<Boolean>("requestOsPin") ?: false
                    if (FocusSessionCoordinator.isLockTaskPermitted(this)) {
                        try {
                            startLockTask()
                            ultraFocusLockTaskRequested = true
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(FocusShieldAccessibilityService.isServiceConnected)
                        }
                    } else if (requestOsPin) {
                        requestUltraFocusLockTask(result)
                    } else {
                        // Universal Accessibility Full-Device Lock succeeds even on devices where OS Screen Pinning is disabled (e.g. MIUI gestures)
                        result.success(FocusShieldAccessibilityService.isServiceConnected)
                    }
                }

                "requestConsumerScreenPinning" -> {
                    requestUltraFocusLockTask(result)
                }

                "stopUltraFocusMode" -> {
                    ultraFocusLockTaskRequested = false
                    ultraFocusHandler.removeCallbacks(ultraFocusPoll)
                    ultraFocusRequestResult?.success(false)
                    ultraFocusRequestResult = null
                    try {
                        val mode = (getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).lockTaskModeState
                        if (mode != ActivityManager.LOCK_TASK_MODE_NONE) stopLockTask()
                    } catch (e: Exception) {
                        result.error("ULTRA_FOCUS_STOP_ERROR", e.localizedMessage, null)
                        return@setMethodCallHandler
                    }
                    result.success(true)
                }

                "startFocusSession" -> {
                    val rawPackages = call.argument<List<String>>("blockedPackages") ?: emptyList()
                    val endTimeMs = call.argument<Number>("endTimeMs")?.toLong() ?: 0L
                    val strictMode = call.argument<Boolean>("strictMode") ?: false
                    val ultraFocusMode = call.argument<Boolean>("ultraFocusMode") ?: false
                    val totalSeconds = call.argument<Number>("totalSeconds")?.toInt() ?: 1500
                    val sessionType = call.argument<String>("sessionType") ?: "focus"
                    val sessionLabel = call.argument<String>("sessionLabel") ?: "Deep Focus Session"
                    val sessionId = call.argument<String>("sessionId") ?: ""
                    val startedAtMs = call.argument<Number>("startedAtMs")?.toLong() ?: System.currentTimeMillis()

                    val needsAccessibility = ultraFocusMode || rawPackages.isNotEmpty()
                    if (needsAccessibility &&
                        !FocusShieldAccessibilityService.isServiceConnected &&
                        !FocusSessionCoordinator.isLockTaskPermitted(this)
                    ) {
                        result.success(
                            mapOf(
                                "started" to false,
                                "reason" to "accessibility_not_connected"
                            )
                        )
                    } else {
                        val snapshot = FocusSessionCoordinator.startSession(
                            context = this,
                            blockedPackages = rawPackages.toSet(),
                            endTimeMs = endTimeMs,
                            strictMode = strictMode,
                            ultraFocusMode = ultraFocusMode,
                            totalSeconds = totalSeconds,
                            sessionType = sessionType,
                            sessionLabel = sessionLabel,
                            sessionId = sessionId,
                            startedAtMs = startedAtMs
                        )
                        result.success(
                            mapOf(
                                "started" to true,
                                "snapshot" to snapshot
                            )
                        )
                    }
                }

                "pauseFocusSession" -> {
                    val remainingSeconds = call.argument<Number>("remainingSeconds")?.toInt()
                    result.success(FocusSessionCoordinator.pauseSession(this, remainingSeconds))
                }

                "resumeFocusSession" -> {
                    val remainingSeconds = call.argument<Number>("remainingSeconds")?.toInt()
                    val snapshot = FocusSessionCoordinator.resumeSession(this, remainingSeconds)
                    result.success(snapshot)
                }

                "resetFocusSession" -> {
                    val clearPending = call.argument<Boolean>("clearPendingCompletion") ?: true
                    result.success(FocusSessionCoordinator.resetSession(this, clearPending))
                }

                "getFocusSessionSnapshot" -> {
                    result.success(FocusSessionCoordinator.getSessionSnapshot(this))
                }

                "acknowledgeNativeCompletion" -> {
                    result.success(FocusShieldPreferences.consumePendingCompletion(this))
                }

                "openScreenPinningSettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SCREEN_PINNING_SETTINGS_ERROR", e.localizedMessage, null)
                    }
                }

                "isXiaomiDevice" -> {
                    result.success(
                        Build.MANUFACTURER.equals("Xiaomi", ignoreCase = true) ||
                            Build.BRAND.equals("Redmi", ignoreCase = true) ||
                            Build.BRAND.equals("Xiaomi", ignoreCase = true)
                    )
                }

                "openXiaomiAutostartSettings" -> {
                    val intents = listOf(
                        Intent("miui.intent.action.OP_AUTO_START").apply {
                            setPackage("com.miui.securitycenter")
                        },
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.parse("package:$packageName")
                        }
                    )
                    val settingsIntent = intents.firstOrNull { it.resolveActivity(packageManager) != null }
                    if (settingsIntent == null) {
                        result.success(false)
                    } else {
                        try {
                            startActivity(settingsIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SETTINGS_ERROR", e.localizedMessage, null)
                        }
                    }
                }

                "getInstalledApps" -> {
                    coroutineScope.launch {
                        try {
                            val apps = withContext(Dispatchers.IO) {
                                InstalledAppsHelper.getInstalledLaunchableApps(this@MainActivity)
                            }
                            result.success(apps)
                        } catch (e: Exception) {
                            result.error("APP_QUERY_ERROR", e.localizedMessage, null)
                        }
                    }
                }

                "startShield" -> {
                    val rawPackages = call.argument<List<String>>("blockedPackages") ?: emptyList()
                    val endTimeMs = call.argument<Number>("endTimeMs")?.toLong() ?: 0L
                    val strictMode = call.argument<Boolean>("strictMode") ?: false
                    val sessionLabel = call.argument<String>("sessionLabel") ?: "Deep Focus Session"
                    val sessionId = call.argument<String>("sessionId") ?: ""

                    // An enabled setting is not proof that Android has the
                    // AccessibilityService bound. Never report blocking as
                    // active unless the service is actually connected.
                    if (rawPackages.isNotEmpty() && !FocusShieldAccessibilityService.isServiceConnected) {
                        result.success(false)
                    } else {
                        FocusShieldPreferences.activateShield(
                            context = this,
                            blockedPackages = rawPackages.toSet(),
                            endTimeMs = endTimeMs,
                            strictMode = strictMode,
                            sessionLabel = sessionLabel,
                            sessionId = sessionId
                        )
                        result.success(true)
                    }
                }

                "stopShield" -> {
                    FocusSessionCoordinator.releaseLocksOnly(this)
                    result.success(true)
                }

                "pauseShield" -> {
                    FocusSessionCoordinator.pauseSession(this)
                    result.success(true)
                }

                "resumeShield" -> {
                    val newEndTimeMs = call.argument<Number>("newEndTimeMs")?.toLong() ?: 0L
                    val remainingSec = if (newEndTimeMs > System.currentTimeMillis()) {
                        ((newEndTimeMs - System.currentTimeMillis() + 999L) / 1000L).toInt()
                    } else null
                    FocusSessionCoordinator.resumeSession(this, remainingSec)
                    result.success(true)
                }

                "setBlockedPackages" -> {
                    val rawPackages = call.argument<List<String>>("blockedPackages") ?: emptyList()
                    FocusShieldPreferences.setBlockedPackages(this, rawPackages.toSet())
                    FocusShieldAccessibilityService.instance?.syncFocusLockState()
                    result.success(true)
                }

                "setAlwaysOnAppBlocking" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val rawPackages = call.argument<List<String>>("blockedPackages")
                    if (rawPackages != null) {
                        FocusShieldPreferences.setBlockedPackages(this, rawPackages.toSet())
                    }
                    FocusShieldPreferences.setAlwaysOnBlockingEnabled(this, enabled)
                    FocusShieldAccessibilityService.instance?.syncFocusLockState()
                    result.success(
                        mapOf(
                            "enabled" to FocusShieldPreferences.isAlwaysOnBlockingEnabled(this),
                            "isServiceEnabled" to isAccessibilityServiceEnabled(this),
                            "isServiceConnected" to FocusShieldAccessibilityService.isServiceConnected
                        )
                    )
                }

                "getAlwaysOnAppBlocking" -> {
                    result.success(FocusShieldPreferences.isAlwaysOnBlockingEnabled(this))
                }

                "getShieldStatus" -> {
                    val isServiceEnabled = isAccessibilityServiceEnabled(this)
                    val isActive = FocusShieldPreferences.isShieldActive(this)
                    val alwaysOn = FocusShieldPreferences.isAlwaysOnBlockingEnabled(this)
                    val interruptionCount = FocusShieldPreferences.getInterruptionCount(this)
                    val endTimeMs = FocusShieldPreferences.getEndTimeMs(this)
                    val isStrict = FocusShieldPreferences.isStrictMode(this)
                    val sessionLabel = FocusShieldPreferences.getSessionLabel(this)
                    val blockedList = FocusShieldPreferences.getBlockedPackages(this).toList()

                    result.success(
                        mapOf(
                            "isActive" to isActive,
                            "alwaysOnBlockingEnabled" to alwaysOn,
                            "isServiceEnabled" to isServiceEnabled,
                            "isServiceConnected" to FocusShieldAccessibilityService.isServiceConnected,
                            "isStrictMode" to isStrict,
                            "interruptionCount" to interruptionCount,
                            "endTimeMs" to endTimeMs,
                            "sessionLabel" to sessionLabel,
                            "blockedPackages" to blockedList,
                            "sessionState" to FocusShieldPreferences.getSessionState(this),
                            "ultraFocusMode" to FocusShieldPreferences.isUltraFocusConfigured(this),
                            "isUltraFocusLockActive" to FocusShieldPreferences.isUltraFocusLockActive(this),
                            "hasOverlayPermission" to FocusSessionCoordinator.hasOverlayPermission(this),
                            "isDeviceOwner" to FocusSessionCoordinator.isDeviceOwner(this),
                            "isLockTaskPermitted" to FocusSessionCoordinator.isLockTaskPermitted(this),
                            "isLockTaskActive" to FocusSessionCoordinator.isLockTaskActive(this)
                        )
                    )
                }

                "resetInterruptionCount" -> {
                    val count = FocusShieldPreferences.getInterruptionCount(this)
                    FocusShieldPreferences.activateShield(
                        context = this,
                        blockedPackages = FocusShieldPreferences.getBlockedPackages(this),
                        endTimeMs = FocusShieldPreferences.getEndTimeMs(this),
                        strictMode = FocusShieldPreferences.isStrictMode(this),
                        sessionLabel = FocusShieldPreferences.getSessionLabel(this),
                        sessionId = FocusShieldPreferences.getSessionId(this),
                        ultraFocusMode = FocusShieldPreferences.isUltraFocusConfigured(this),
                        totalDurationMs = FocusShieldPreferences.getTotalDurationMs(this),
                        sessionType = FocusShieldPreferences.getSessionType(this),
                        startedAtMs = FocusShieldPreferences.getStartedAtMs(this)
                    )
                    result.success(count)
                }

                "playAmbientSound" -> {
                    val type = call.argument<String>("type") ?: "rain"
                    val volume = call.argument<Number>("volume")?.toFloat() ?: 0.6f
                    AmbientSoundscapePlayer.play(type, volume)
                    result.success(true)
                }

                "playCustomMusic" -> {
                    val filePath = call.argument<String>("filePath") ?: ""
                    val volume = call.argument<Number>("volume")?.toFloat() ?: 0.6f
                    AmbientSoundscapePlayer.playCustom(filePath, volume)
                    result.success(true)
                }

                "stopAmbientSound" -> {
                    AmbientSoundscapePlayer.stop()
                    result.success(true)
                }

                "setAmbientVolume" -> {
                    val volume = call.argument<Number>("volume")?.toFloat() ?: 0.6f
                    AmbientSoundscapePlayer.setVolume(volume)
                    result.success(true)
                }

                "isShortFormBlockingEnabled" -> {
                    result.success(false)
                }

                "setShortFormBlockingEnabled" -> {
                    result.success(true)
                }

                "getQuickPassStatus" -> {
                    result.success(
                        mapOf(
                            "isGranted" to false,
                            "remainingSeconds" to 0,
                            "blockedCount" to 0
                        )
                    )
                }

                "grantQuickPass" -> {
                    result.success(true)
                }

                "clearQuickPass" -> {
                    result.success(true)
                }

                "getCustomBlockingConfig" -> {
                    result.success(CustomBlockingMediaManager.getConfigMap(this))
                }

                "setCustomBlockingEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    CustomBlockingMediaManager.setCustomBlockingEnabled(this, enabled)
                    result.success(CustomBlockingMediaManager.getConfigMap(this))
                }

                "setCustomBlockingMuted" -> {
                    val muted = call.argument<Boolean>("muted") ?: false
                    CustomBlockingMediaManager.setVideoMuted(this, muted)
                    result.success(CustomBlockingMediaManager.getConfigMap(this))
                }

                "pickCustomBlockingPhoto" -> {
                    launchCustomBlockingMediaPicker(
                        mediaType = CustomBlockingMediaManager.TYPE_PHOTO,
                        mimeType = "image/*",
                        requestCode = REQUEST_PICK_CUSTOM_PHOTO,
                        result = result
                    )
                }

                "pickCustomBlockingVideo" -> {
                    launchCustomBlockingMediaPicker(
                        mediaType = CustomBlockingMediaManager.TYPE_VIDEO,
                        mimeType = "video/*",
                        requestCode = REQUEST_PICK_CUSTOM_VIDEO,
                        result = result
                    )
                }

                "clearCustomBlockingMedia" -> {
                    coroutineScope.launch {
                        try {
                            val updated = withContext(Dispatchers.IO) {
                                CustomBlockingMediaManager.clearCustomMedia(this@MainActivity)
                            }
                            result.success(updated)
                        } catch (e: Exception) {
                            result.error("CUSTOM_BLOCK_CLEAR_ERROR", e.localizedMessage, null)
                        }
                    }
                }

                else -> result.notImplemented()
                }
        }

        // 2. Notifications & Screen Time Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIFICATIONS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isUsageStatsPermissionGranted" -> {
                    result.success(isUsageStatsPermissionGranted(this))
                }

                "openUsageStatsSettings" -> {
                    try {
                        val pkgIntent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                            data = Uri.fromParts("package", packageName, null)
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                            pkgIntent.resolveActivity(packageManager) != null
                        ) {
                            try {
                                startActivity(pkgIntent)
                                result.success(true)
                                return@setMethodCallHandler
                            } catch (_: Throwable) {}
                        }
                        val fallbackIntent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        startActivity(fallbackIntent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SETTINGS_ERROR", e.localizedMessage, null)
                    }
                }

                "isNotificationPermissionGranted" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            android.Manifest.permission.POST_NOTIFICATIONS
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    } else {
                        val manager = NotificationManagerCompat.from(this)
                        result.success(manager.areNotificationsEnabled())
                    }
                }

                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 101)
                    }
                    result.success(true)
                }

                "startScreenTimeMonitoring" -> {
                    ScreenTimePreferences.setMonitoringEnabled(this, true)
                    ScreenTimeMonitoringService.start(this)
                    result.success(true)
                }

                "stopScreenTimeMonitoring" -> {
                    ScreenTimePreferences.setMonitoringEnabled(this, false)
                    ScreenTimeMonitoringService.stop(this)
                    result.success(true)
                }

                "getScreenTimeStatus" -> {
                    val hasUsage = isUsageStatsPermissionGranted(this)
                    val isMonitoring = ScreenTimeMonitoringService.isServiceRunning || ScreenTimePreferences.isMonitoringEnabled(this)

                    val stats = if (hasUsage) {
                        ScreenTimeHelper.getTodayUsageStats(this)
                    } else {
                        emptyMap()
                    }

                    val totalMins = (stats["totalScreenTimeMinutes"] as? Int) ?: 0
                    val currentPkg = (stats["currentPackage"] as? String)?.ifBlank {
                        ScreenTimeMonitoringService.currentForegroundPackage
                    } ?: ScreenTimeMonitoringService.currentForegroundPackage
                    val currentApp = (stats["currentAppName"] as? String)?.ifBlank {
                        if (currentPkg.isNotBlank()) AppDailyLimitManager.resolveAppLabel(this, currentPkg) else ""
                    } ?: ""
                    val currentAppMins = (stats["currentAppMinutes"] as? Int) ?: 0
                    val category = (stats["category"] as? String)
                        ?: ScreenTimeMonitoringService.latestCategory

                    result.success(
                        mapOf(
                            "totalScreenTimeMinutes" to totalMins,
                            "currentPackage" to currentPkg,
                            "currentAppName" to currentApp,
                            "currentAppMinutes" to currentAppMins,
                            "category" to category,
                            "isMonitoring" to isMonitoring,
                            "hasUsagePermission" to hasUsage
                        )
                    )
                }

                "getDigitalWellbeingStats" -> {
                    val hasUsage = isUsageStatsPermissionGranted(this)
                    if (hasUsage) {
                        coroutineScope.launch {
                            try {
                                val stats = withContext(Dispatchers.IO) {
                                    ScreenTimeHelper.getTodayUsageStats(this@MainActivity)
                                }
                                result.success(stats)
                            } catch (e: Exception) {
                                result.error("DIGITAL_WELLBEING_ERROR", e.localizedMessage, null)
                            }
                        }
                    } else {
                        result.success(emptyMap<String, Any>())
                    }
                }

                "getAppUsageAndLimits" -> {
                    coroutineScope.launch {
                        try {
                            val payload = withContext(Dispatchers.IO) {
                                AppDailyLimitManager.getAppsUsageAndLimitsPayload(this@MainActivity)
                            }
                            result.success(payload)
                        } catch (e: Exception) {
                            result.error("APP_LIMITS_ERROR", e.localizedMessage, null)
                        }
                    }
                }

                "setAppDailyLimit" -> {
                    val packageName = call.argument<String>("packageName") ?: ""
                    val limitMinutes = (call.argument<Any>("limitMinutes") as? Number)?.toInt() ?: 0
                    if (packageName.isBlank()) {
                        result.error("INVALID_ARG", "packageName is required", null)
                    } else {
                        AppDailyLimitManager.setAppLimit(this@MainActivity, packageName, limitMinutes)
                        coroutineScope.launch {
                            try {
                                val payload = withContext(Dispatchers.IO) {
                                    AppDailyLimitManager.getAppsUsageAndLimitsPayload(this@MainActivity)
                                }
                                result.success(payload)
                            } catch (e: Exception) {
                                result.error("APP_LIMITS_ERROR", e.localizedMessage, null)
                            }
                        }
                    }
                }

                "removeAppDailyLimit" -> {
                    val packageName = call.argument<String>("packageName") ?: ""
                    if (packageName.isBlank()) {
                        result.error("INVALID_ARG", "packageName is required", null)
                    } else {
                        AppDailyLimitManager.removeAppLimit(this@MainActivity, packageName)
                        coroutineScope.launch {
                            try {
                                val payload = withContext(Dispatchers.IO) {
                                    AppDailyLimitManager.getAppsUsageAndLimitsPayload(this@MainActivity)
                                }
                                result.success(payload)
                            } catch (e: Exception) {
                                result.error("APP_LIMITS_ERROR", e.localizedMessage, null)
                            }
                        }
                    }
                }

                "setAppAskBeforeOpen" -> {
                    val packageName = call.argument<String>("packageName") ?: ""
                    val askBeforeOpen = call.argument<Boolean>("askBeforeOpen")
                    if (packageName.isBlank()) {
                        result.error("INVALID_ARG", "packageName is required", null)
                    } else {
                        AppDailyLimitManager.setAppAskBeforeOpen(this@MainActivity, packageName, askBeforeOpen)
                        coroutineScope.launch {
                            try {
                                val payload = withContext(Dispatchers.IO) {
                                    AppDailyLimitManager.getAppsUsageAndLimitsPayload(this@MainActivity)
                                }
                                result.success(payload)
                            } catch (e: Exception) {
                                result.error("APP_LIMITS_ERROR", e.localizedMessage, null)
                            }
                        }
                    }
                }

                "toggleAppLimitEnabled" -> {
                    val packageName = call.argument<String>("packageName") ?: ""
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    if (packageName.isBlank()) {
                        result.error("INVALID_ARG", "packageName is required", null)
                    } else {
                        AppDailyLimitManager.toggleAppLimitEnabled(this@MainActivity, packageName, enabled)
                        coroutineScope.launch {
                            try {
                                val payload = withContext(Dispatchers.IO) {
                                    AppDailyLimitManager.getAppsUsageAndLimitsPayload(this@MainActivity)
                                }
                                result.success(payload)
                            } catch (e: Exception) {
                                result.error("APP_LIMITS_ERROR", e.localizedMessage, null)
                            }
                        }
                    }
                }

                "updateReGainConfig" -> {
                    call.argument<Boolean>("autoLimitsEnabled")?.let {
                        AppDailyLimitManager.setAutoLimitsEnabled(this@MainActivity, it)
                    }
                    call.argument<Boolean>("askBeforeOpenDefault")?.let {
                        AppDailyLimitManager.setAskBeforeOpenDefault(this@MainActivity, it)
                    }
                    call.argument<String>("askBeforeOpenScope")?.let {
                        AppDailyLimitManager.setAskBeforeOpenScope(this@MainActivity, it)
                    }
                    call.argument<String>("topPillMode")?.let {
                        AppDailyLimitManager.setTopPillMode(this@MainActivity, it)
                    }
                    call.argument<Boolean>("preLimitRemindersEnabled")?.let {
                        AppDailyLimitManager.setPreLimitRemindersEnabled(this@MainActivity, it)
                    }
                    (call.argument<Any>("maxEmergencyUsesPerDay") as? Number)?.toInt()?.let {
                        AppDailyLimitManager.setMaxEmergencyUsesPerDay(this@MainActivity, it)
                    }
                    (call.argument<Any>("emergencyDurationMinutes") as? Number)?.toInt()?.let {
                        AppDailyLimitManager.setEmergencyDurationMinutes(this@MainActivity, it)
                    }
                    coroutineScope.launch {
                        try {
                            val payload = withContext(Dispatchers.IO) {
                                AppDailyLimitManager.getAppsUsageAndLimitsPayload(this@MainActivity)
                            }
                            result.success(payload)
                        } catch (e: Exception) {
                            result.error("APP_LIMITS_ERROR", e.localizedMessage, null)
                        }
                    }
                }

                "applySmartAutoLimits" -> {
                    val overwrite = call.argument<Boolean>("overwrite") ?: false
                    coroutineScope.launch {
                        try {
                            val payload = withContext(Dispatchers.IO) {
                                AppDailyLimitManager.ensureAutoLimitsSeeded(
                                    this@MainActivity,
                                    forceReseed = true,
                                    overwriteCustomized = overwrite
                                )
                                AppDailyLimitManager.getAppsUsageAndLimitsPayload(this@MainActivity)
                            }
                            result.success(payload)
                        } catch (e: Exception) {
                            result.error("APP_LIMITS_ERROR", e.localizedMessage, null)
                        }
                    }
                }

                "isIgnoringBatteryOptimizations" -> {
                    result.success(BatteryOptimizationHelper.isIgnoringBatteryOptimizations(this))
                }

                "requestIgnoreBatteryOptimizations" -> {
                    result.success(BatteryOptimizationHelper.requestIgnoreBatteryOptimizations(this))
                }

                "openOemBackgroundSettings" -> {
                    result.success(BatteryOptimizationHelper.openOemBackgroundSettings(this))
                }

                "getDeviceSetupStatus" -> {
                    val hasUsage = isUsageStatsPermissionGranted(this)
                    val accEnabled = isAccessibilityServiceEnabled(this)
                    val accConnected = FocusShieldAccessibilityService.isServiceConnected
                    val hasOverlay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(this)
                    } else true
                    val batteryUnrestricted = BatteryOptimizationHelper.isIgnoringBatteryOptimizations(this)
                    result.success(
                        mapOf(
                            "hasUsagePermission" to hasUsage,
                            "isAccessibilityEnabled" to accEnabled,
                            "isAccessibilityConnected" to accConnected,
                            "hasOverlayPermission" to hasOverlay,
                            "isIgnoringBatteryOptimizations" to batteryUnrestricted,
                            "manufacturer" to BatteryOptimizationHelper.getDeviceManufacturerSummary()
                        )
                    )
                }

                "getAppUsageMap" -> {
                    val hasUsage = isUsageStatsPermissionGranted(this)
                    if (hasUsage) {
                        val stats = ScreenTimeHelper.getTodayUsageStats(this)
                        val map = stats["appUsageMinutes"] as? Map<*, *> ?: emptyMap<String, Int>()
                        result.success(map)
                    } else {
                        result.success(emptyMap<String, Int>())
                    }
                }

                "getInstagramReelStats" -> {
                    result.success(
                        InstagramReelTracker.getStats(
                            this,
                            isAccessibilityServiceEnabled(this),
                            FocusShieldAccessibilityService.isServiceConnected
                        )
                    )
                }

                "setReelsLimitConfig" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val dailyLimit = (call.argument<Any>("dailyLimit") as? Number)?.toInt()
                        ?: InstagramReelTracker.DEFAULT_DAILY_REELS_LIMIT
                    InstagramReelTracker.setReelsLimitConfig(this, enabled, dailyLimit)
                    result.success(
                        InstagramReelTracker.getStats(
                            this,
                            isAccessibilityServiceEnabled(this),
                            FocusShieldAccessibilityService.isServiceConnected
                        )
                    )
                }

                "updateAppCategories" -> {
                    val map = call.argument<Map<String, String>>("categories") ?: emptyMap()
                    ScreenTimePreferences.saveAppCategories(this, map)
                    result.success(true)
                }

                "getAppCategories" -> {
                    result.success(ScreenTimePreferences.getAppCategories(this))
                }

                "setDistractionPreferences" -> {
                    val limit = call.argument<Int>("limitMinutes") ?: 30
                    val autoShield = call.argument<Boolean>("autoShield") ?: true
                    ScreenTimePreferences.setDistractionLimitMinutes(this, limit)
                    ScreenTimePreferences.setAutoShieldOnLimit(this, autoShield)
                    result.success(true)
                }

                "setNotificationPreferences" -> {
                    val habitEnabled = call.argument<Boolean>("habitReminders") ?: true
                    val taskEnabled = call.argument<Boolean>("taskAlerts") ?: true
                    val morning = call.argument<String>("morningTime") ?: "08:30"
                    val evening = call.argument<String>("eveningTime") ?: "20:00"

                    ScreenTimePreferences.setHabitRemindersEnabled(this, habitEnabled)
                    ScreenTimePreferences.setTaskAlertsEnabled(this, taskEnabled)
                    ScreenTimePreferences.setMorningReminderTime(this, morning)
                    ScreenTimePreferences.setEveningReminderTime(this, evening)
                    result.success(true)
                }

                "scheduleHabitReminder" -> {
                    val id = call.argument<String>("id") ?: ""
                    val title = call.argument<String>("title") ?: ""
                    val duration = call.argument<Int>("duration") ?: 15
                    val hour = call.argument<Int>("hour") ?: 8
                    val minute = call.argument<Int>("minute") ?: 30
                    scheduleHabitAlarm(this, id, title, duration, hour, minute)
                    result.success(true)
                }

                "cancelHabitReminder" -> {
                    val id = call.argument<String>("id") ?: ""
                    cancelHabitAlarm(this, id)
                    result.success(true)
                }

                "scheduleTaskAlert" -> {
                    val id = call.argument<String>("id") ?: ""
                    val title = call.argument<String>("title") ?: ""
                    val dueTimestampMs = call.argument<Number>("dueTimestampMs")?.toLong() ?: 0L
                    scheduleTaskAlarms(this, id, title, dueTimestampMs)
                    result.success(true)
                }

                "cancelTaskAlert" -> {
                    val id = call.argument<String>("id") ?: ""
                    cancelTaskAlarms(this, id)
                    result.success(true)
                }

                "scheduleFlexibleReminder" -> {
                    val id = call.argument<String>("id") ?: ""
                    val title = call.argument<String>("title") ?: ""
                    val description = call.argument<String>("description")
                    val targetType = call.argument<String>("targetType") ?: "standalone"
                    val targetId = call.argument<String>("targetId")
                    val triggerType = call.argument<String>("triggerType") ?: "fixed_time"
                    val intervalMinutes = call.argument<Int>("intervalMinutes") ?: 60
                    val windowStartHour = call.argument<Int>("windowStartHour") ?: 9
                    val windowStartMinute = call.argument<Int>("windowStartMinute") ?: 0
                    val windowEndHour = call.argument<Int>("windowEndHour") ?: 21
                    val windowEndMinute = call.argument<Int>("windowEndMinute") ?: 0
                    val fixedHour = call.argument<Int>("fixedHour") ?: 10
                    val fixedMinute = call.argument<Int>("fixedMinute") ?: 0
                    val daysOfWeek = call.argument<String>("daysOfWeek") ?: "1,2,3,4,5,6,7"
                    val priority = call.argument<String>("priority") ?: "medium"
                    val isSticky = call.argument<Boolean>("isSticky") ?: false
                    val soundMode = call.argument<String>("soundMode") ?: "gentle_chime"
                    val isEnabled = call.argument<Boolean>("isEnabled") ?: true

                    if (!isEnabled) {
                        cancelFlexibleReminderAlarm(this, id)
                    } else {
                        scheduleFlexibleReminderAlarm(
                            context = this,
                            id = id,
                            title = title,
                            description = description,
                            targetType = targetType,
                            targetId = targetId,
                            triggerType = triggerType,
                            intervalMinutes = intervalMinutes,
                            windowStartHour = windowStartHour,
                            windowStartMinute = windowStartMinute,
                            windowEndHour = windowEndHour,
                            windowEndMinute = windowEndMinute,
                            fixedHour = fixedHour,
                            fixedMinute = fixedMinute,
                            daysOfWeek = daysOfWeek,
                            priority = priority,
                            isSticky = isSticky,
                            soundMode = soundMode
                        )
                    }
                    result.success(true)
                }

                "cancelFlexibleReminder" -> {
                    val id = call.argument<String>("id") ?: ""
                    cancelFlexibleReminderAlarm(this, id)
                    result.success(true)
                }

                "showFlexibleReminderNow" -> {
                    val id = call.argument<String>("id") ?: ""
                    val title = call.argument<String>("title") ?: ""
                    val description = call.argument<String>("description")
                    val targetType = call.argument<String>("targetType") ?: "standalone"
                    val targetId = call.argument<String>("targetId")
                    val priority = call.argument<String>("priority") ?: "medium"
                    val isSticky = call.argument<Boolean>("isSticky") ?: false
                    val soundMode = call.argument<String>("soundMode") ?: "gentle_chime"
                    val intervalMinutes = call.argument<Int>("intervalMinutes")
                    val triggerType = call.argument<String>("triggerType")

                    AreteNotificationHelper.showFlexibleReminderNotification(
                        context = this,
                        reminderId = id,
                        title = title,
                        description = description,
                        targetType = targetType,
                        targetId = targetId,
                        priority = priority,
                        isSticky = isSticky,
                        soundMode = soundMode,
                        intervalMinutes = intervalMinutes,
                        triggerType = triggerType
                    )
                    result.success(true)
                }

                "popPendingActions" -> {
                    val actions = ScreenTimePreferences.popPendingActions(this)
                    result.success(actions)
                }

                "getInitialAction" -> {
                    if (initialAction != null) {
                        val map = mapOf(
                            "action" to initialAction,
                            "durationMinutes" to initialDurationMinutes
                        )
                        initialAction = null
                        result.success(map)
                    } else {
                        result.success(null)
                    }
                }

                "openNotificationSettings" -> {
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SETTINGS_ERROR", e.localizedMessage, null)
                    }
                }

                "showFocusTimerNotification" -> {
                    val remainingSeconds = call.argument<Int>("remainingSeconds") ?: 0
                    val totalSeconds = call.argument<Int>("totalSeconds") ?: 0
                    val isRunning = call.argument<Boolean>("isRunning") ?: true
                    val sessionType = call.argument<String>("sessionType") ?: "focus"
                    val sessionLabel = call.argument<String>("sessionLabel")

                    currentRemainingSeconds = remainingSeconds
                    if (totalSeconds > 0) currentTotalSeconds = totalSeconds
                    isTimerRunning = isRunning
                    currentIsBreak = sessionType.lowercase() != "focus"

                    if (FloatingTimerOverlayService.isOverlayShowing) {
                        FloatingTimerOverlayService.update(
                            context = this,
                            remainingSeconds = remainingSeconds,
                            totalSeconds = currentTotalSeconds,
                            isRunning = isRunning,
                            isBreak = currentIsBreak
                        )
                    }

                    AreteNotificationHelper.showFocusTimerNotification(
                        context = this,
                        remainingSeconds = remainingSeconds,
                        totalSeconds = totalSeconds,
                        isRunning = isRunning,
                        sessionType = sessionType,
                        sessionLabel = sessionLabel,
                        ultraFocusMode = FocusShieldPreferences.isUltraFocusLockActive(this)
                    )
                    result.success(true)
                }

                "cancelFocusTimerNotification" -> {
                    isTimerRunning = false
                    FloatingTimerOverlayService.hide(this)
                    AreteNotificationHelper.cancelFocusTimerNotification(this)
                    result.success(true)
                }

                "showFocusCompletionNotification" -> {
                    val durationMinutes = call.argument<Int>("durationMinutes") ?: 25
                    val sessionType = call.argument<String>("sessionType") ?: "focus"
                    isTimerRunning = false
                    FloatingTimerOverlayService.hide(this)
                    AreteNotificationHelper.showFocusCompletionNotification(this, durationMinutes, sessionType)
                    result.success(true)
                }

                "showTestNotification" -> {
                    AreteNotificationHelper.showTestNotification(this)
                    result.success(true)
                }

                "getMotivationStatus" -> {
                    result.success(MotivationalNotificationManager.getStatusMap(this))
                }

                "setMotivationEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    MotivationalNotificationManager.setEnabled(this, enabled)
                    result.success(MotivationalNotificationManager.getStatusMap(this))
                }

                "sendTestMotivationalNotification" -> {
                    val sent = MotivationalNotificationManager.sendImmediatePreview(this)
                    result.success(
                        mapOf(
                            "sent" to sent,
                            "status" to MotivationalNotificationManager.getStatusMap(this)
                        )
                    )
                }

                "getMotivationalMessages" -> {
                    result.success(
                        MotivationalNotificationManager.SHARED_MESSAGES.map { entry ->
                            mapOf(
                                "id" to entry.id,
                                "categoryId" to entry.category.id,
                                "categoryLabel" to entry.category.label,
                                "title" to entry.notificationTitle,
                                "shortText" to entry.shortText,
                                "extendedNote" to entry.extendedNote,
                                "inspirationTag" to entry.inspirationTag
                            )
                        }
                    )
                }

                "canScheduleExactAlarms" -> {
                    val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        (getSystemService(Context.ALARM_SERVICE) as? AlarmManager)?.canScheduleExactAlarms() ?: true
                    } else {
                        true
                    }
                    result.success(canExact)
                }

                "requestExactAlarmPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        try {
                            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                data = Uri.parse("package:$packageName")
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SETTINGS_ERROR", e.localizedMessage, null)
                        }
                    } else {
                        result.success(true)
                    }
                }

                else -> result.notImplemented()
            }
        }

        // 3. Native System Overlay (WindowManager) Channel
        pipMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "isPipSupported", "isOverlaySupported" -> {
                        val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
                        result.success(supported)
                    }

                    "hasOverlayPermission" -> {
                        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Settings.canDrawOverlays(this@MainActivity)
                        } else true
                        result.success(granted)
                    }

                    "requestOverlayPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            try {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName")
                                ).apply {
                                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("PERMISSION_ERROR", e.localizedMessage, null)
                            }
                        } else {
                            result.success(true)
                        }
                    }

                    "isPipMode", "isOverlayShowing" -> {
                        result.success(FloatingTimerOverlayService.isOverlayShowing)
                    }

                    "enterPip", "showOverlay" -> {
                        val remaining = call.argument<Int>("remainingSeconds") ?: currentRemainingSeconds
                        val total = call.argument<Int>("totalSeconds") ?: currentTotalSeconds
                        val running = call.argument<Boolean>("isRunning") ?: isTimerRunning
                        val breakSession = call.argument<Boolean>("isBreak") ?: currentIsBreak
                        currentRemainingSeconds = remaining
                        if (total > 0) currentTotalSeconds = total
                        isTimerRunning = running
                        currentIsBreak = breakSession
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && Settings.canDrawOverlays(this@MainActivity)) {
                            FloatingTimerOverlayService.show(this@MainActivity, remaining, currentTotalSeconds, running, breakSession)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }

                    "setAutoEnterEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        autoEnterOverlayEnabled = enabled
                        if (!enabled) {
                            FloatingTimerOverlayService.hide(this@MainActivity)
                        }
                        result.success(true)
                    }

                    "exitPip", "hideOverlay" -> {
                        FloatingTimerOverlayService.hide(this@MainActivity)
                        result.success(true)
                    }

                    "updateOverlay" -> {
                        val remaining = call.argument<Int>("remainingSeconds") ?: currentRemainingSeconds
                        val total = call.argument<Int>("totalSeconds") ?: currentTotalSeconds
                        val running = call.argument<Boolean>("isRunning") ?: isTimerRunning
                        val breakSession = call.argument<Boolean>("isBreak") ?: currentIsBreak
                        currentRemainingSeconds = remaining
                        if (total > 0) currentTotalSeconds = total
                        isTimerRunning = running
                        currentIsBreak = breakSession
                        FloatingTimerOverlayService.update(this@MainActivity, remaining, currentTotalSeconds, running, breakSession)
                        result.success(true)
                    }

                    "syncOverlayTheme" -> {
                        val backgroundCanvas = call.argument<String>("backgroundCanvas") ?: "#F7F7F5"
                        val surfaceCard = call.argument<String>("surfaceCard") ?: "#FFFFFF"
                        val surfaceSubtle = call.argument<String>("surfaceSubtle") ?: "#EFEFE9"
                        val primaryAccent = call.argument<String>("primaryAccent") ?: "#1F4E3D"
                        val primaryContainer = call.argument<String>("primaryContainer") ?: "#E4EDE8"
                        val textPrimary = call.argument<String>("textPrimary") ?: "#161817"
                        val textSecondary = call.argument<String>("textSecondary") ?: "#6B706C"
                        val hairlineDivider = call.argument<String>("hairlineDivider") ?: "#EAEAE4"
                        val overlayOpacity = (call.argument<Double>("overlayOpacity") ?: 1.0).coerceIn(0.40, 1.0)
                        val blockCardOpacity = (call.argument<Double>("blockCardOpacity") ?: 0.35).coerceIn(0.0, 1.0)
                        val blockCustomText = call.argument<String>("blockCustomText") ?: "Lock in. Future you is watching."
                        val blockTextPosition = call.argument<String>("blockTextPosition") ?: "above"
                        val blockTextSizeSp = (call.argument<Double>("blockTextSizeSp") ?: 16.0).coerceIn(12.0, 28.0)
                        val isDark = call.argument<Boolean>("isDark") ?: false
                        FloatingTimerOverlayService.saveAndApplyTheme(
                            context = this@MainActivity,
                            backgroundCanvas = backgroundCanvas,
                            surfaceCard = surfaceCard,
                            surfaceSubtle = surfaceSubtle,
                            primaryAccent = primaryAccent,
                            primaryContainer = primaryContainer,
                            textPrimary = textPrimary,
                            textSecondary = textSecondary,
                            hairlineDivider = hairlineDivider,
                            overlayOpacity = overlayOpacity,
                            isDark = isDark
                        )
                        BlockingOverlayCardBuilder.saveBlockHudConfig(
                            context = this@MainActivity,
                            opacity = blockCardOpacity.toFloat(),
                            customText = blockCustomText,
                            textPosition = blockTextPosition,
                            textSizeSp = blockTextSizeSp.toFloat()
                        )
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun launchCustomBlockingMediaPicker(
        mediaType: String,
        mimeType: String,
        requestCode: Int,
        result: MethodChannel.Result
    ) {
        if (pendingCustomMediaResult != null) {
            result.error("PICKER_BUSY", "Another gallery selection is already open.", null)
            return
        }
        pendingCustomMediaResult = result
        pendingCustomMediaType = mediaType
        try {
            val openDocIntent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = mimeType
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            if (openDocIntent.resolveActivity(packageManager) != null) {
                @Suppress("DEPRECATION")
                startActivityForResult(openDocIntent, requestCode)
                return
            }
            val getContentIntent = Intent(Intent.ACTION_GET_CONTENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = mimeType
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            @Suppress("DEPRECATION")
            startActivityForResult(
                Intent.createChooser(
                    getContentIntent,
                    if (mediaType == CustomBlockingMediaManager.TYPE_VIDEO) "Select Video" else "Select Photo"
                ),
                requestCode
            )
        } catch (e: Exception) {
            pendingCustomMediaResult = null
            result.error("PICKER_LAUNCH_ERROR", e.localizedMessage, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_PICK_CUSTOM_PHOTO || requestCode == REQUEST_PICK_CUSTOM_VIDEO) {
            val callback = pendingCustomMediaResult
            val targetType = pendingCustomMediaType
            pendingCustomMediaResult = null
            if (callback != null) {
                val uri = if (resultCode == android.app.Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    callback.success(CustomBlockingMediaManager.getConfigMap(this))
                } else {
                    coroutineScope.launch {
                        try {
                            val updated = withContext(Dispatchers.IO) {
                                CustomBlockingMediaManager.copyUriToInternalStorage(
                                    context = this@MainActivity,
                                    uri = uri,
                                    forcedType = targetType
                                )
                            }
                            callback.success(updated)
                        } catch (e: Exception) {
                            callback.error("CUSTOM_MEDIA_COPY_ERROR", e.localizedMessage, null)
                        }
                    }
                }
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        pendingCustomMediaResult = null
        if (activeInstance == this) {
            activeInstance = null
        }
        isMainActivityForeground = false
        FloatingTimerOverlayService.hide(this)
        AmbientSoundscapePlayer.stop()
        super.onDestroy()
    }

    private fun isAccessibilityServiceEnabled(context: Context): Boolean =
        FocusShieldAccessibilityService.isAccessibilityServiceEnabledInSettings(context)

    private fun isUsageStatsPermissionGranted(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        } else {
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun scheduleHabitAlarm(context: Context, id: String, title: String, duration: Int, hour: Int, minute: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, AreteAlarmReceiver::class.java).apply {
            action = AreteAlarmReceiver.ACTION_ALARM_HABIT
            putExtra(AreteNotificationHelper.EXTRA_ITEM_ID, id)
            putExtra(AreteNotificationHelper.EXTRA_ITEM_TITLE, title)
            putExtra(AreteNotificationHelper.EXTRA_DURATION_MINS, duration)
        }
        val reqCode = (id.hashCode() and 0x7FFFFFFF) % 100000 + 1000
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getBroadcast(context, reqCode, intent, flags)

        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }

        AreteAlarmHelper.scheduleAlarmSafe(alarmManager, calendar.timeInMillis, pendingIntent)
    }

    private fun cancelHabitAlarm(context: Context, id: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, AreteAlarmReceiver::class.java).apply {
            action = AreteAlarmReceiver.ACTION_ALARM_HABIT
        }
        val reqCode = (id.hashCode() and 0x7FFFFFFF) % 100000 + 1000
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getBroadcast(context, reqCode, intent, flags)
        alarmManager.cancel(pendingIntent)
    }

    private fun scheduleTaskAlarms(context: Context, id: String, title: String, dueTimestampMs: Long) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val now = System.currentTimeMillis()
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        // 1. Exact due time
        if (dueTimestampMs > now) {
            val exactIntent = Intent(context, AreteAlarmReceiver::class.java).apply {
                action = AreteAlarmReceiver.ACTION_ALARM_TASK_DUE
                putExtra(AreteNotificationHelper.EXTRA_ITEM_ID, id)
                putExtra(AreteNotificationHelper.EXTRA_ITEM_TITLE, title)
                putExtra(AreteNotificationHelper.EXTRA_IS_FIFTEEN_MIN, false)
            }
            val exactReqCode = (id.hashCode() and 0x7FFFFFFF) % 100000 + 2000
            val exactPending = PendingIntent.getBroadcast(context, exactReqCode, exactIntent, flags)
            scheduleAlarmSafe(alarmManager, dueTimestampMs, exactPending)
        }

        // 2. 15-minute warning alert
        val fifteenMinBefore = dueTimestampMs - (15 * 60 * 1000L)
        if (fifteenMinBefore > now) {
            val warningIntent = Intent(context, AreteAlarmReceiver::class.java).apply {
                action = AreteAlarmReceiver.ACTION_ALARM_TASK_DUE
                putExtra(AreteNotificationHelper.EXTRA_ITEM_ID, id)
                putExtra(AreteNotificationHelper.EXTRA_ITEM_TITLE, title)
                putExtra(AreteNotificationHelper.EXTRA_IS_FIFTEEN_MIN, true)
            }
            val warningReqCode = (id.hashCode() and 0x7FFFFFFF) % 100000 + 3000
            val warningPending = PendingIntent.getBroadcast(context, warningReqCode, warningIntent, flags)
            scheduleAlarmSafe(alarmManager, fifteenMinBefore, warningPending)
        }
    }

    private fun cancelTaskAlarms(context: Context, id: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val exactIntent = Intent(context, AreteAlarmReceiver::class.java).apply {
            action = AreteAlarmReceiver.ACTION_ALARM_TASK_DUE
        }
        val exactReqCode = (id.hashCode() and 0x7FFFFFFF) % 100000 + 2000
        val exactPending = PendingIntent.getBroadcast(context, exactReqCode, exactIntent, flags)
        alarmManager.cancel(exactPending)

        val warningIntent = Intent(context, AreteAlarmReceiver::class.java).apply {
            action = AreteAlarmReceiver.ACTION_ALARM_TASK_DUE
        }
        val warningReqCode = (id.hashCode() and 0x7FFFFFFF) % 100000 + 3000
        val warningPending = PendingIntent.getBroadcast(context, warningReqCode, warningIntent, flags)
        alarmManager.cancel(warningPending)
    }

    private fun scheduleFlexibleReminderAlarm(
        context: Context,
        id: String,
        title: String,
        description: String?,
        targetType: String,
        targetId: String?,
        triggerType: String,
        intervalMinutes: Int,
        windowStartHour: Int,
        windowStartMinute: Int,
        windowEndHour: Int,
        windowEndMinute: Int,
        fixedHour: Int,
        fixedMinute: Int,
        daysOfWeek: String?,
        priority: String,
        isSticky: Boolean,
        soundMode: String
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, AreteAlarmReceiver::class.java).apply {
            action = AreteAlarmReceiver.ACTION_ALARM_FLEXIBLE_REMINDER
            putExtra(AreteNotificationHelper.EXTRA_REMINDER_ID, id)
            putExtra(AreteNotificationHelper.EXTRA_ITEM_TITLE, title)
            putExtra("extra_description", description)
            putExtra(AreteNotificationHelper.EXTRA_TARGET_TYPE, targetType)
            putExtra(AreteNotificationHelper.EXTRA_TARGET_ID, targetId)
            putExtra(AreteNotificationHelper.EXTRA_TRIGGER_TYPE, triggerType)
            putExtra(AreteNotificationHelper.EXTRA_INTERVAL_MINS, intervalMinutes)
            putExtra(AreteAlarmReceiver.EXTRA_WINDOW_START_HOUR, windowStartHour)
            putExtra(AreteAlarmReceiver.EXTRA_WINDOW_START_MINUTE, windowStartMinute)
            putExtra(AreteAlarmReceiver.EXTRA_WINDOW_END_HOUR, windowEndHour)
            putExtra(AreteAlarmReceiver.EXTRA_WINDOW_END_MINUTE, windowEndMinute)
            putExtra(AreteAlarmReceiver.EXTRA_FIXED_HOUR, fixedHour)
            putExtra(AreteAlarmReceiver.EXTRA_FIXED_MINUTE, fixedMinute)
            putExtra(AreteAlarmReceiver.EXTRA_DAYS_OF_WEEK, daysOfWeek)
            putExtra(AreteNotificationHelper.EXTRA_PRIORITY, priority)
            putExtra(AreteNotificationHelper.EXTRA_IS_STICKY, isSticky)
            putExtra(AreteNotificationHelper.EXTRA_SOUND_MODE, soundMode)
        }

        val reqCode = (id.hashCode() and 0x7FFFFFFF) % 100000 + 4000
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getBroadcast(context, reqCode, intent, flags)

        val triggerAtMs = if (triggerType == "interval") {
            val nowCal = Calendar.getInstance()
            val currentMinutes = nowCal.get(Calendar.HOUR_OF_DAY) * 60 + nowCal.get(Calendar.MINUTE)
            val startMinutes = windowStartHour * 60 + windowStartMinute
            val endMinutes = windowEndHour * 60 + windowEndMinute

            val inWindow = if (startMinutes <= endMinutes) {
                currentMinutes in startMinutes..endMinutes
            } else {
                currentMinutes >= startMinutes || currentMinutes <= endMinutes
            }

            if (inWindow) {
                System.currentTimeMillis() + (intervalMinutes * 60 * 1000L)
            } else {
                Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, windowStartHour)
                    set(Calendar.MINUTE, windowStartMinute)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                    if (timeInMillis <= System.currentTimeMillis()) {
                        add(Calendar.DAY_OF_YEAR, 1)
                    }
                }.timeInMillis
            }
        } else {
            val daysList = if (!daysOfWeek.isNullOrBlank()) {
                daysOfWeek.split(",").mapNotNull { it.trim().toIntOrNull() }
            } else {
                listOf(1, 2, 3, 4, 5, 6, 7)
            }
            val cal = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, fixedHour)
                set(Calendar.MINUTE, fixedMinute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) {
                    add(Calendar.DAY_OF_YEAR, 1)
                }
            }
            for (i in 0..7) {
                val dow = cal.get(Calendar.DAY_OF_WEEK)
                val iso = if (dow == Calendar.SUNDAY) 7 else dow - 1
                if (daysList.contains(iso)) break
                cal.add(Calendar.DAY_OF_YEAR, 1)
            }
            cal.timeInMillis
        }

        scheduleAlarmSafe(alarmManager, triggerAtMs, pendingIntent)
    }

    private fun cancelFlexibleReminderAlarm(context: Context, id: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, AreteAlarmReceiver::class.java).apply {
            action = AreteAlarmReceiver.ACTION_ALARM_FLEXIBLE_REMINDER
        }
        val reqCode = (id.hashCode() and 0x7FFFFFFF) % 100000 + 4000
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getBroadcast(context, reqCode, intent, flags)
        alarmManager.cancel(pendingIntent)
        AreteNotificationHelper.cancelNotification(context, reqCode)
    }

    private fun scheduleAlarmSafe(alarmManager: AlarmManager, triggerAtMs: Long, pendingIntent: PendingIntent) {
        AreteAlarmHelper.scheduleAlarmSafe(alarmManager, triggerAtMs, pendingIntent)
    }

    override fun onResume() {
        super.onResume()
        activeInstance = this
        isMainActivityForeground = true
        updateBackLockState()
        MotivationalNotificationManager.deliverIfOverdue(this)
        // Overlay is never shown while user is actively inside Areté
        FloatingTimerOverlayService.hide(this)
        InstagramReelTracker.dismissReelsBlockedOverlay()
        LiveUsageOverlayController.hideAll(this)
        FocusShieldAccessibilityService.instance?.onAreteForegroundResumed()
        ScreenTimeHelper.invalidateCache()
        coroutineScope.launch(Dispatchers.IO) {
            AppDailyLimitManager.ensureAutoLimitsSeeded(this@MainActivity, forceReseed = false)
            AreteScreenTimeWidgetProvider.updateAllWidgets(this@MainActivity)
        }
        if (ScreenTimePreferences.isMonitoringEnabled(this) &&
            (isUsageStatsPermissionGranted(this) || isAccessibilityServiceEnabled(this)) &&
            !ScreenTimeMonitoringService.isServiceRunning
        ) {
            ScreenTimeMonitoringService.start(this)
        }
        if (FocusShieldPreferences.isUltraFocusLockActive(this) &&
            FocusSessionCoordinator.isLockTaskPermitted(this)
        ) {
            val mode = (getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).lockTaskModeState
            if (mode == ActivityManager.LOCK_TASK_MODE_NONE) {
                try {
                    startLockTask()
                    ultraFocusLockTaskRequested = true
                } catch (_: Exception) {}
            }
        }
    }

    override fun onPause() {
        isMainActivityForeground = false
        super.onPause()
        // If an Ultra Pro Max session is actively RUNNING and Areté leaves foreground, sync enforcement
        if (FocusShieldPreferences.isUltraFocusLockActive(this)) {
            FocusShieldAccessibilityService.instance?.syncFocusLockState()
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus && FocusShieldPreferences.isUltraFocusLockActive(this)) {
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            if (pm?.isInteractive != false && km?.isKeyguardLocked != true) {
                FocusShieldAccessibilityService.instance?.onMainWindowFocusLost()
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        if (FocusShieldPreferences.isUltraFocusLockActive(this)) {
            return
        }
        super.onBackPressed()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode == KeyEvent.KEYCODE_BACK &&
            FocusShieldPreferences.isUltraFocusLockActive(this)
        ) {
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (FocusShieldPreferences.isUltraFocusLockActive(this)) {
            FloatingTimerOverlayService.hide(this)
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            if (pm?.isInteractive != false && km?.isKeyguardLocked != true) {
                FocusShieldAccessibilityService.instance?.syncFocusLockState()
            }
            return
        }
        // Automatically spawn native floating overlay micro circular bubble when user minimizes app during a normal active focus session
        if (autoEnterOverlayEnabled && isTimerRunning) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && Settings.canDrawOverlays(this)) {
                FloatingTimerOverlayService.show(
                    context = this,
                    remainingSeconds = currentRemainingSeconds,
                    totalSeconds = currentTotalSeconds,
                    isRunning = true,
                    isBreak = currentIsBreak
                )
            }
        }
    }
}
