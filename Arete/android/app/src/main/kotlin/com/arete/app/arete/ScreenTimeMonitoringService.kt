package com.arete.app.arete

import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log

class ScreenTimeMonitoringService : Service() {

    companion object {
        private const val TAG = "ScreenTimeService"

        @Volatile
        var isServiceRunning: Boolean = false
            private set

        @Volatile
        var currentForegroundPackage: String = ""

        @Volatile
        var currentForegroundClass: String = ""

        @Volatile
        var latestTotalScreenTimeMinutes: Int = 0

        @Volatile
        var latestCurrentAppName: String = ""

        @Volatile
        var latestCurrentAppMinutes: Int = 0

        @Volatile
        var latestCategory: String = "neutral"

        fun start(context: Context) {
            val appCtx = context.applicationContext
            val intent = Intent(appCtx, ScreenTimeMonitoringService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    appCtx.startForegroundService(intent)
                } else {
                    appCtx.startService(intent)
                }
            } catch (t: Throwable) {
                Log.w(TAG, "Unable to start ScreenTimeMonitoringService: ${t.message}")
            }
        }

        fun stop(context: Context) {
            try {
                val appCtx = context.applicationContext
                appCtx.stopService(Intent(appCtx, ScreenTimeMonitoringService::class.java))
            } catch (_: Throwable) {}
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var receiverRegistered = false
    private var lastNotificationUpdateMs = 0L
    private var lastWidgetUpdateMs = 0L

    private val screenStateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent?) {
            val action = intent?.action ?: return
            when (action) {
                Intent.ACTION_SCREEN_OFF -> {
                    handler.removeCallbacks(updateRunnable)
                    AppDailyLimitManager.onScreenOff(this@ScreenTimeMonitoringService)
                    LiveUsageOverlayController.hideAll(this@ScreenTimeMonitoringService)
                    ScreenTimeHelper.invalidateCache()
                }
                Intent.ACTION_SCREEN_ON, Intent.ACTION_USER_PRESENT -> {
                    ScreenTimeHelper.invalidateCache()
                    handler.removeCallbacks(updateRunnable)
                    handler.post(updateRunnable)
                }
            }
        }
    }

    private val updateRunnable = object : Runnable {
        override fun run() {
            var nextDelayMs = 3000L
            try {
                nextDelayMs = pollScreenTimeAndApp()
            } catch (e: Exception) {
                Log.e(TAG, "Error polling screen time: ${e.message}")
            }
            if (ScreenTimeHelper.isDeviceAwakeAndUnlocked(this@ScreenTimeMonitoringService)) {
                handler.postDelayed(this, nextDelayMs)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        isServiceRunning = true
        Log.i(TAG, "ScreenTimeMonitoringService created.")

        val initialNotification = AreteNotificationHelper.buildScreenTimeNotification(
            context = this,
            totalScreenTimeMinutes = latestTotalScreenTimeMinutes,
            foregroundAppPackage = currentForegroundPackage,
            foregroundAppName = if (latestCurrentAppName.isNotBlank()) latestCurrentAppName else "Areté Live Guard",
            foregroundDurationMinutes = latestCurrentAppMinutes,
            category = latestCategory
        )
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    AreteNotificationHelper.NOTIFICATION_ID_SCREEN_TIME,
                    initialNotification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                )
            } else {
                startForeground(AreteNotificationHelper.NOTIFICATION_ID_SCREEN_TIME, initialNotification)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to startForeground: ${e.localizedMessage}")
        }

        registerScreenReceiver()
        AppDailyLimitManager.ensureAutoLimitsSeeded(this, forceReseed = false)
        handler.post(updateRunnable)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        handler.removeCallbacks(updateRunnable)
        handler.post(updateRunnable)
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        if (ScreenTimePreferences.isMonitoringEnabled(this)) {
            start(this)
        }
    }

    override fun onDestroy() {
        isServiceRunning = false
        handler.removeCallbacks(updateRunnable)
        if (receiverRegistered) {
            try {
                unregisterReceiver(screenStateReceiver)
            } catch (_: Throwable) {}
            receiverRegistered = false
        }
        LiveUsageOverlayController.hideAll(this)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (_: Throwable) {}
        Log.i(TAG, "ScreenTimeMonitoringService destroyed.")
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun registerScreenReceiver() {
        if (receiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(screenStateReceiver, filter, RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(screenStateReceiver, filter)
            }
            receiverRegistered = true
        } catch (_: Throwable) {}
    }

    private fun pollScreenTimeAndApp(): Long {
        MotivationalNotificationManager.deliverIfOverdue(this)

        if (!ScreenTimeHelper.isDeviceAwakeAndUnlocked(this)) {
            LiveUsageOverlayController.hideAll(this)
            return 5000L
        }

        val now = System.currentTimeMillis()
        val hasUsage = AppDailyLimitManager.isUsageStatsPermissionGranted(this)
        val snapshot = if (hasUsage) ScreenTimeHelper.getTodaySnapshot(this, forceRefresh = false) else null

        val activePkg = when {
            FocusShieldAccessibilityService.isServiceConnected && currentForegroundPackage.isNotBlank() ->
                currentForegroundPackage
            snapshot != null && snapshot.currentPackage.isNotBlank() ->
                snapshot.currentPackage
            else -> currentForegroundPackage
        }
        if (!FocusShieldAccessibilityService.isServiceConnected && snapshot != null) {
            currentForegroundPackage = snapshot.currentPackage
        }

        // Drive ReGain top pill, mindful prompts, pre-limit reminders, and block screen
        // while strictly suppressing all overlays during UPI / banking / payment flows.
        if (PaymentSafetyHelper.shouldSuppressOverlays(activePkg, currentForegroundClass)) {
            if (PaymentSafetyHelper.isPaymentOrUpiContext(activePkg, currentForegroundClass)) {
                PaymentSafetyHelper.markPaymentInteractionNow()
            }
            FocusShieldAccessibilityService.instance?.syncPaymentSafeMode(true)
            LiveUsageOverlayController.hideAll(this)
            FloatingTimerOverlayService.suppressForPayment(this)
        } else {
            FocusShieldAccessibilityService.instance?.syncPaymentSafeMode(false)
            FloatingTimerOverlayService.restoreAfterPayment(this)
            LiveUsageOverlayController.evaluateAndApply(this, activePkg, currentForegroundClass)
        }

        val totalMinutes = if (snapshot != null) {
            (snapshot.totalScreenTimeMs / 60_000L).toInt()
        } else {
            latestTotalScreenTimeMinutes
        }

        val appLabel = if (activePkg.isNotBlank() && !ScreenTimeHelper.isExcluded(this, activePkg)) {
            AppDailyLimitManager.resolveAppLabel(this, activePkg)
        } else {
            ""
        }
        val appUsedMs = if (activePkg.isNotBlank()) {
            AppDailyLimitManager.getTodayUsedMs(this, activePkg, forceRefresh = false)
        } else 0L
        val appMinutes = (appUsedMs / 60_000L).toInt()
        val category = ScreenTimePreferences.getAppCategory(this, activePkg, appLabel)
        val configuredLimit = if (activePkg.isNotBlank()) {
            AppDailyLimitManager.getConfiguredLimitMinutes(this, activePkg)
        } else 0

        latestTotalScreenTimeMinutes = totalMinutes
        latestCurrentAppName = appLabel
        latestCurrentAppMinutes = appMinutes
        latestCategory = category

        if (now - lastNotificationUpdateMs >= 5_000L) {
            lastNotificationUpdateMs = now
            AreteNotificationHelper.updateScreenTimeNotification(
                context = this,
                totalScreenTimeMinutes = totalMinutes,
                foregroundAppPackage = activePkg,
                foregroundAppName = appLabel,
                foregroundDurationMinutes = appMinutes,
                category = category,
                dailyLimitMinutes = configuredLimit
            )
        }

        if (now - lastWidgetUpdateMs >= 20_000L) {
            lastWidgetUpdateMs = now
            AreteScreenTimeWidgetProvider.updateAllWidgets(this)
        }

        // Poll at 1s when user is in a limited app so ReGain session countdown & limits stay exact
        return if (configuredLimit > 0 && activePkg.isNotBlank() && !MainActivity.isMainActivityForeground) {
            1000L
        } else {
            3000L
        }
    }
}
