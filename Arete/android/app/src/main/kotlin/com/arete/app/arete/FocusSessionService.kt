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

/**
 * Foreground keep-alive service for active RUNNING Focus Sessions (Normal & Ultra Pro Max Lock).
 * Keeps countdown notifications accurate in background, listens for SCREEN_ON / USER_PRESENT to
 * enforce Ultra Lock immediately after unlock, and releases restrictions cleanly at completion.
 */
class FocusSessionService : Service() {

    companion object {
        private const val TAG = "FocusSessionService"

        @Volatile
        var isRunning: Boolean = false
            private set

        fun start(context: Context) {
            val appCtx = context.applicationContext
            if (FocusShieldPreferences.getSessionState(appCtx) != FocusShieldPreferences.STATE_RUNNING) {
                return
            }
            val intent = Intent(appCtx, FocusSessionService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    appCtx.startForegroundService(intent)
                } else {
                    appCtx.startService(intent)
                }
            } catch (t: Throwable) {
                Log.w(TAG, "Unable to start FocusSessionService: ${t.message}")
            }
        }

        fun stop(context: Context) {
            val appCtx = context.applicationContext
            try {
                appCtx.stopService(Intent(appCtx, FocusSessionService::class.java))
            } catch (_: Throwable) {}
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var receiverRegistered = false

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent?) {
            val action = intent?.action ?: return
            if (action == Intent.ACTION_SCREEN_ON || action == Intent.ACTION_USER_PRESENT) {
                val state = FocusShieldPreferences.getSessionState(this@FocusSessionService)
                if (state == FocusShieldPreferences.STATE_RUNNING) {
                    val endTime = FocusShieldPreferences.getEndTimeMs(this@FocusSessionService)
                    if (endTime > 0L && System.currentTimeMillis() >= endTime) {
                        FocusSessionCoordinator.completeSessionNaturally(this@FocusSessionService)
                    } else if (FocusShieldPreferences.isUltraFocusLockActive(this@FocusSessionService)) {
                        FocusShieldAccessibilityService.instance?.syncFocusLockState()
                    }
                }
            }
        }
    }

    private val tickRunnable = object : Runnable {
        override fun run() {
            val state = FocusShieldPreferences.getSessionState(this@FocusSessionService)
            if (state != FocusShieldPreferences.STATE_RUNNING) {
                stopForegroundAndSelf()
                return
            }

            val endTime = FocusShieldPreferences.getEndTimeMs(this@FocusSessionService)
            val now = System.currentTimeMillis()
            if (endTime > 0L && now >= endTime) {
                FocusSessionCoordinator.completeSessionNaturally(this@FocusSessionService)
                stopForegroundAndSelf()
                return
            }

            val remainingSec = if (endTime > 0L) {
                ((endTime - now + 999L) / 1000L).toInt().coerceAtLeast(1)
            } else {
                0
            }
            val totalSec = (FocusShieldPreferences.getTotalDurationMs(this@FocusSessionService) / 1000L)
                .toInt()
                .coerceAtLeast(remainingSec)
            val isUltra = FocusShieldPreferences.isUltraFocusConfigured(this@FocusSessionService)

            AreteNotificationHelper.showFocusTimerNotification(
                context = this@FocusSessionService,
                remainingSeconds = remainingSec,
                totalSeconds = totalSec,
                isRunning = true,
                sessionType = FocusShieldPreferences.getSessionType(this@FocusSessionService),
                sessionLabel = FocusShieldPreferences.getSessionLabel(this@FocusSessionService),
                ultraFocusMode = isUltra
            )

            handler.postDelayed(this, 1000L)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        promoteToForeground()
        registerScreenEvents()
        handler.post(tickRunnable)
        Log.i(TAG, "FocusSessionService created.")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (FocusShieldPreferences.getSessionState(this) != FocusShieldPreferences.STATE_RUNNING) {
            stopForegroundAndSelf()
            return START_NOT_STICKY
        }
        promoteToForeground()
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        // If user swiped Areté from Recents during an active lock session, restore enforcement
        if (FocusShieldPreferences.getSessionState(this) == FocusShieldPreferences.STATE_RUNNING) {
            FocusShieldAccessibilityService.instance?.syncFocusLockState()
        }
    }

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacks(tickRunnable)
        if (receiverRegistered) {
            try {
                unregisterReceiver(screenReceiver)
            } catch (_: Throwable) {}
            receiverRegistered = false
        }
        super.onDestroy()
        Log.i(TAG, "FocusSessionService destroyed.")
    }

    private fun promoteToForeground() {
        val remainingMs = FocusShieldPreferences.getRemainingMs(this)
        val remainingSec = ((remainingMs + 999L) / 1000L).toInt().coerceAtLeast(0)
        val totalSec = (FocusShieldPreferences.getTotalDurationMs(this) / 1000L).toInt()
            .coerceAtLeast(remainingSec)
        val notification = AreteNotificationHelper.buildFocusTimerNotification(
            context = this,
            remainingSeconds = remainingSec,
            totalSeconds = totalSec,
            isRunning = true,
            sessionType = FocusShieldPreferences.getSessionType(this),
            sessionLabel = FocusShieldPreferences.getSessionLabel(this),
            ultraFocusMode = FocusShieldPreferences.isUltraFocusConfigured(this)
        )
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    AreteNotificationHelper.NOTIFICATION_ID_FOCUS_TIMER,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                )
            } else {
                startForeground(AreteNotificationHelper.NOTIFICATION_ID_FOCUS_TIMER, notification)
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Failed promoteToForeground: ${t.message}")
        }
    }

    private fun registerScreenEvents() {
        if (receiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(screenReceiver, filter, RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(screenReceiver, filter)
            }
            receiverRegistered = true
        } catch (_: Throwable) {}
    }

    private fun stopForegroundAndSelf() {
        isRunning = false
        handler.removeCallbacks(tickRunnable)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_DETACH)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(false)
            }
        } catch (_: Throwable) {
            @Suppress("DEPRECATION")
            stopForeground(false)
        }
        stopSelf()
    }
}
