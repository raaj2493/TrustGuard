package com.arete.app.arete

import android.app.ActivityManager
import android.app.AlarmManager
import android.app.PendingIntent
import android.app.admin.DevicePolicyManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.util.Log

/**
 * Single authoritative native coordinator for Focus Sessions (both Normal Shield & Ultra Pro Max Lock).
 * Keeps persisted preferences, foreground countdown service, exact completion alarms, Accessibility
 * full-device lock enforcement, LockTask kiosk mode, system notifications, and Flutter state in sync.
 */
object FocusSessionCoordinator {
    private const val TAG = "FocusSessionCoordinator"
    private const val FOCUS_COMPLETE_ALARM_REQ_CODE = 9099

    @Synchronized
    fun startSession(
        context: Context,
        blockedPackages: Set<String>,
        endTimeMs: Long,
        strictMode: Boolean,
        ultraFocusMode: Boolean,
        totalSeconds: Int,
        sessionType: String,
        sessionLabel: String,
        sessionId: String,
        startedAtMs: Long = System.currentTimeMillis()
    ): Map<String, Any> {
        val appCtx = context.applicationContext
        FocusShieldPreferences.activateShield(
            context = appCtx,
            blockedPackages = blockedPackages,
            endTimeMs = endTimeMs,
            strictMode = strictMode,
            sessionLabel = sessionLabel,
            sessionId = sessionId,
            ultraFocusMode = ultraFocusMode,
            totalDurationMs = totalSeconds.coerceAtLeast(1) * 1000L,
            sessionType = sessionType,
            startedAtMs = startedAtMs
        )

        scheduleCompletionAlarm(appCtx, endTimeMs)
        FocusSessionService.start(appCtx)

        val remainingSec = FocusShieldPreferences.getRemainingMs(appCtx)
            .let { ((it + 999L) / 1000L).toInt().coerceAtLeast(1) }
        AreteNotificationHelper.showFocusTimerNotification(
            context = appCtx,
            remainingSeconds = remainingSec,
            totalSeconds = totalSeconds.coerceAtLeast(remainingSec),
            isRunning = true,
            sessionType = sessionType,
            sessionLabel = sessionLabel,
            ultraFocusMode = ultraFocusMode
        )

        FocusShieldAccessibilityService.instance?.syncFocusLockState()
        if (ultraFocusMode) {
            MotivationalNotificationManager.onUltraFocusStarted(appCtx)
            tryEnableDeviceOwnerLockTask(appCtx)
        }

        val snapshot = getSessionSnapshot(appCtx)
        MainActivity.notifyNativeFocusStateChanged(snapshot)
        Log.i(TAG, "Started Focus Session (ultra=$ultraFocusMode, strict=$strictMode, remaining=${remainingSec}s)")
        return snapshot
    }

    @Synchronized
    fun pauseSession(
        context: Context,
        remainingSecondsOverride: Int? = null
    ): Map<String, Any> {
        val appCtx = context.applicationContext
        val overrideMs = remainingSecondsOverride?.takeIf { it > 0 }?.toLong()?.times(1000L)
        val preservedMs = FocusShieldPreferences.pauseShield(appCtx, overrideMs)

        cancelCompletionAlarm(appCtx)
        FocusSessionService.stop(appCtx)
        FloatingTimerOverlayService.hide(appCtx)
        FocusShieldAccessibilityService.instance?.syncFocusLockState()
        MainActivity.releaseLockTaskSafely()
        MotivationalNotificationManager.onUltraFocusReleased(appCtx)

        val remainingSec = ((preservedMs + 999L) / 1000L).toInt().coerceAtLeast(1)
        val totalSec = (FocusShieldPreferences.getTotalDurationMs(appCtx) / 1000L).toInt()
            .coerceAtLeast(remainingSec)
        val sessionType = FocusShieldPreferences.getSessionType(appCtx)
        val sessionLabel = FocusShieldPreferences.getSessionLabel(appCtx)
        val isUltra = FocusShieldPreferences.isUltraFocusConfigured(appCtx)

        AreteNotificationHelper.showFocusTimerNotification(
            context = appCtx,
            remainingSeconds = remainingSec,
            totalSeconds = totalSec,
            isRunning = false,
            sessionType = sessionType,
            sessionLabel = sessionLabel,
            ultraFocusMode = isUltra
        )

        val snapshot = getSessionSnapshot(appCtx)
        MainActivity.notifyNativeFocusStateChanged(snapshot)
        Log.i(TAG, "Paused Focus Session cleanly; restrictions released (remaining=${remainingSec}s)")
        return snapshot
    }

    @Synchronized
    fun resumeSession(
        context: Context,
        remainingSecondsOverride: Int? = null
    ): Map<String, Any> {
        val appCtx = context.applicationContext
        val storedRemainingMs = FocusShieldPreferences.getRemainingMs(appCtx)
        val remainingMs = remainingSecondsOverride?.takeIf { it > 0 }?.toLong()?.times(1000L)
            ?: storedRemainingMs

        if (remainingMs <= 0L) {
            return resetSession(appCtx)
        }

        val newEndTimeMs = System.currentTimeMillis() + remainingMs
        FocusShieldPreferences.resumeShield(appCtx, newEndTimeMs)

        scheduleCompletionAlarm(appCtx, newEndTimeMs)
        FocusSessionService.start(appCtx)
        FocusShieldAccessibilityService.instance?.syncFocusLockState()

        val isUltra = FocusShieldPreferences.isUltraFocusConfigured(appCtx)
        if (isUltra) {
            MotivationalNotificationManager.onUltraFocusStarted(appCtx)
            tryEnableDeviceOwnerLockTask(appCtx)
        }

        val remainingSec = ((remainingMs + 999L) / 1000L).toInt().coerceAtLeast(1)
        val totalSec = (FocusShieldPreferences.getTotalDurationMs(appCtx) / 1000L).toInt()
            .coerceAtLeast(remainingSec)
        AreteNotificationHelper.showFocusTimerNotification(
            context = appCtx,
            remainingSeconds = remainingSec,
            totalSeconds = totalSec,
            isRunning = true,
            sessionType = FocusShieldPreferences.getSessionType(appCtx),
            sessionLabel = FocusShieldPreferences.getSessionLabel(appCtx),
            ultraFocusMode = isUltra
        )

        val snapshot = getSessionSnapshot(appCtx)
        MainActivity.notifyNativeFocusStateChanged(snapshot)
        Log.i(TAG, "Resumed Focus Session from saved ${remainingSec}s (ultra=$isUltra)")
        return snapshot
    }

    @Synchronized
    fun resetSession(
        context: Context,
        clearPendingCompletion: Boolean = true
    ): Map<String, Any> {
        val appCtx = context.applicationContext
        cancelCompletionAlarm(appCtx)
        FocusSessionService.stop(appCtx)
        FloatingTimerOverlayService.hide(appCtx)
        AreteNotificationHelper.cancelFocusTimerNotification(appCtx)

        FocusShieldPreferences.deactivateShield(appCtx)
        if (clearPendingCompletion) {
            FocusShieldPreferences.consumePendingCompletion(appCtx)
        }

        FocusShieldAccessibilityService.instance?.syncFocusLockState()
        MainActivity.releaseLockTaskSafely()
        MotivationalNotificationManager.onUltraFocusReleased(appCtx)

        val snapshot = getSessionSnapshot(appCtx)
        MainActivity.notifyNativeFocusStateChanged(snapshot)
        Log.i(TAG, "Reset/ended Focus Session cleanly; all restrictions released")
        return snapshot
    }

    /**
     * Releases active blocking overlays & LockTask without clearing paused/pending timer records,
     * used when toggling Focus Shield switch OFF independently.
     */
    @Synchronized
    fun releaseLocksOnly(context: Context) {
        val appCtx = context.applicationContext
        cancelCompletionAlarm(appCtx)
        FocusSessionService.stop(appCtx)
        FocusShieldPreferences.deactivateShield(appCtx)
        FocusShieldAccessibilityService.instance?.syncFocusLockState()
        MainActivity.releaseLockTaskSafely()
        MotivationalNotificationManager.onUltraFocusReleased(appCtx)
    }

    /**
     * Invoked when the session countdown reaches 0 inside native FocusSessionService or AlarmReceiver
     * (for instance while Areté UI is backgrounded, screen off, or process was killed).
     */
    @Synchronized
    fun completeSessionNaturally(context: Context): Map<String, Any> {
        val appCtx = context.applicationContext
        val totalMs = FocusShieldPreferences.getTotalDurationMs(appCtx)
        val sessionType = FocusShieldPreferences.getSessionType(appCtx)
        val wasRunning = FocusShieldPreferences.isUltraFocusConfigured(appCtx) ||
            totalMs > 0L ||
            FocusShieldPreferences.getEndTimeMs(appCtx) > 0L

        if (!wasRunning && !FocusShieldPreferences.isCompletionPending(appCtx)) {
            return resetSession(appCtx, clearPendingCompletion = false)
        }

        val alreadyCompleted = FocusShieldPreferences.isCompletionPending(appCtx)
        if (!alreadyCompleted && FocusShieldPreferences.getEndTimeMs(appCtx) > 0L) {
            FocusShieldPreferences.markNativeCompletion(appCtx)
            val durationMinutes = (totalMs / 60000L).toInt().coerceIn(1, 480)
            AreteNotificationHelper.showFocusCompletionNotification(
                context = appCtx,
                durationMinutes = durationMinutes,
                sessionType = sessionType
            )
        } else {
            FocusShieldPreferences.deactivateShield(appCtx)
        }

        cancelCompletionAlarm(appCtx)
        FocusSessionService.stop(appCtx)
        FloatingTimerOverlayService.hide(appCtx)
        AreteNotificationHelper.cancelFocusTimerNotification(appCtx)
        FocusShieldAccessibilityService.instance?.syncFocusLockState()
        MainActivity.releaseLockTaskSafely()
        MotivationalNotificationManager.onUltraFocusReleased(appCtx)

        val snapshot = getSessionSnapshot(appCtx)
        MainActivity.notifyNativeFocusStateChanged(snapshot)
        Log.i(TAG, "Focus Session completed naturally; all restrictions released")
        return snapshot
    }

    /**
     * Reconciles background services and exact completion alarms on boot or service creation
     * without ever re-activating restrictions if the user intentionally PAUSED the session.
     */
    fun recoverAfterBootOrRestart(context: Context) {
        val appCtx = context.applicationContext
        when (FocusShieldPreferences.getSessionState(appCtx)) {
            FocusShieldPreferences.STATE_RUNNING -> {
                val endTimeMs = FocusShieldPreferences.getEndTimeMs(appCtx)
                if (endTimeMs > System.currentTimeMillis()) {
                    scheduleCompletionAlarm(appCtx, endTimeMs)
                    FocusSessionService.start(appCtx)
                    if (FocusShieldPreferences.isUltraFocusLockActive(appCtx)) {
                        MotivationalNotificationManager.onUltraFocusStarted(appCtx)
                    }
                    FocusShieldAccessibilityService.instance?.syncFocusLockState()
                    Log.i(TAG, "Recovered RUNNING Focus Session on restart/boot")
                } else {
                    completeSessionNaturally(appCtx)
                }
            }
            FocusShieldPreferences.STATE_PAUSED -> {
                // Critical safety invariant: never reactivate locks while PAUSED!
                FocusShieldAccessibilityService.instance?.syncFocusLockState()
                MainActivity.releaseLockTaskSafely()
                Log.i(TAG, "Preserved PAUSED Focus Session without reactivating locks")
            }
            else -> {
                FocusShieldAccessibilityService.instance?.syncFocusLockState()
                MainActivity.releaseLockTaskSafely()
            }
        }
    }

    fun getSessionSnapshot(context: Context): Map<String, Any> {
        val appCtx = context.applicationContext
        // If time already expired natively before UI synced, complete cleanly
        val rawEndTime = FocusShieldPreferences.getEndTimeMs(appCtx)
        val explicitRunning = FocusShieldPreferences.isShieldActive(appCtx)
        if (!explicitRunning &&
            FocusShieldPreferences.getSessionState(appCtx) == FocusShieldPreferences.STATE_IDLE &&
            rawEndTime > 0L &&
            System.currentTimeMillis() >= rawEndTime
        ) {
            completeSessionNaturally(appCtx)
        }

        val state = FocusShieldPreferences.getSessionState(appCtx)
        val remainingMs = FocusShieldPreferences.getRemainingMs(appCtx)
        val remainingSec = if (remainingMs > 0L) ((remainingMs + 999L) / 1000L).toInt() else 0
        val totalSec = (FocusShieldPreferences.getTotalDurationMs(appCtx) / 1000L).toInt()

        return mapOf(
            "sessionState" to state,
            "isActive" to FocusShieldPreferences.isShieldActive(appCtx),
            "isUltraFocusLockActive" to FocusShieldPreferences.isUltraFocusLockActive(appCtx),
            "ultraFocusMode" to FocusShieldPreferences.isUltraFocusConfigured(appCtx),
            "strictMode" to FocusShieldPreferences.isStrictMode(appCtx),
            "remainingSeconds" to remainingSec,
            "totalSeconds" to totalSec,
            "endTimeMs" to FocusShieldPreferences.getEndTimeMs(appCtx),
            "sessionType" to FocusShieldPreferences.getSessionType(appCtx),
            "startedAtMs" to FocusShieldPreferences.getStartedAtMs(appCtx),
            "interruptionCount" to FocusShieldPreferences.getInterruptionCount(appCtx),
            "completionPending" to FocusShieldPreferences.isCompletionPending(appCtx),
            "isServiceConnected" to FocusShieldAccessibilityService.isServiceConnected,
            "hasOverlayPermission" to hasOverlayPermission(appCtx),
            "isDeviceOwner" to isDeviceOwner(appCtx),
            "isLockTaskPermitted" to isLockTaskPermitted(appCtx),
            "isLockTaskActive" to isLockTaskActive(appCtx)
        )
    }

    fun hasOverlayPermission(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(context)
        } else {
            true
        }
    }

    fun isDeviceOwner(context: Context): Boolean {
        return try {
            val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            dpm?.isDeviceOwnerApp(context.packageName) == true
        } catch (_: Throwable) {
            false
        }
    }

    fun isLockTaskPermitted(context: Context): Boolean {
        return try {
            val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            dpm?.isLockTaskPermitted(context.packageName) == true
        } catch (_: Throwable) {
            false
        }
    }

    fun isLockTaskActive(context: Context): Boolean {
        return try {
            val am = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
            val mode = am?.lockTaskModeState ?: ActivityManager.LOCK_TASK_MODE_NONE
            mode != ActivityManager.LOCK_TASK_MODE_NONE
        } catch (_: Throwable) {
            false
        }
    }

    fun tryEnableDeviceOwnerLockTask(context: Context) {
        if (!isDeviceOwner(context)) return
        try {
            val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager ?: return
            val admin = AreteDeviceAdminReceiver.getComponentName(context)
            dpm.setLockTaskPackages(admin, arrayOf(context.packageName))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                dpm.setLockTaskFeatures(
                    admin,
                    DevicePolicyManager.LOCK_TASK_FEATURE_NONE
                )
            }
            MainActivity.engageDeviceOwnerLockTaskIfForeground()
        } catch (t: Throwable) {
            Log.w(TAG, "Device owner LockTask configuration failed: ${t.message}")
        }
    }

    private fun scheduleCompletionAlarm(context: Context, endTimeMs: Long) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, AreteAlarmReceiver::class.java).apply {
            action = AreteAlarmReceiver.ACTION_FOCUS_COMPLETE
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            FOCUS_COMPLETE_ALARM_REQ_CODE,
            intent,
            flags
        )
        AreteAlarmHelper.scheduleAlarmSafe(alarmManager, endTimeMs, pendingIntent)
    }

    private fun cancelCompletionAlarm(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, AreteAlarmReceiver::class.java).apply {
            action = AreteAlarmReceiver.ACTION_FOCUS_COMPLETE
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            FOCUS_COMPLETE_ALARM_REQ_CODE,
            intent,
            flags
        )
        alarmManager.cancel(pendingIntent)
    }
}
