package com.arete.app.arete

import android.content.Context
import android.content.SharedPreferences

object FocusShieldPreferences {
    private const val PREFS_NAME = "arete_focus_shield_prefs"

    const val STATE_IDLE = "idle"
    const val STATE_RUNNING = "running"
    const val STATE_PAUSED = "paused"

    private const val KEY_IS_ACTIVE = "shield_is_active"
    private const val KEY_BLOCKED_PACKAGES = "shield_blocked_packages"
    private const val KEY_SESSION_END_TIME_MS = "shield_end_time_ms"
    private const val KEY_STRICT_MODE = "shield_strict_mode"
    private const val KEY_SESSION_LABEL = "shield_session_label"
    private const val KEY_SESSION_ID = "shield_session_id"
    private const val KEY_INTERRUPTION_COUNT = "shield_interruption_count"
    private const val KEY_LAST_INTERRUPTED_PACKAGE = "shield_last_pkg"
    private const val KEY_LAST_INTERRUPTED_TIME = "shield_last_time"

    private const val KEY_SESSION_STATE = "shield_session_state_v2"
    private const val KEY_ULTRA_FOCUS_MODE = "shield_ultra_focus_mode_v2"
    private const val KEY_PAUSED_REMAINING_MS = "shield_paused_remaining_ms_v2"
    private const val KEY_TOTAL_DURATION_MS = "shield_total_duration_ms_v2"
    private const val KEY_SESSION_TYPE = "shield_session_type_v2"
    private const val KEY_STARTED_AT_MS = "shield_started_at_ms_v2"

    private const val KEY_COMPLETION_PENDING = "shield_completion_pending_v2"
    private const val KEY_COMPLETED_DURATION_MS = "shield_completed_duration_ms_v2"
    private const val KEY_COMPLETED_STARTED_AT_MS = "shield_completed_started_at_ms_v2"
    private const val KEY_COMPLETED_TYPE = "shield_completed_type_v2"
    private const val KEY_COMPLETED_INTERRUPTIONS = "shield_completed_interruptions_v2"
    private const val KEY_COMPLETED_ULTRA = "shield_completed_ultra_v2"
    private const val KEY_COMPLETED_STRICT = "shield_completed_strict_v2"
    private const val KEY_ALWAYS_ON_BLOCKING = "shield_always_on_blocking_v1"

    private fun getPrefs(context: Context): SharedPreferences {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    /**
     * Authoritative persisted focus session state ("idle", "running", or "paused").
     * Automatically heals expired or corrupt running timestamps back to IDLE without blocking.
     */
    fun getSessionState(context: Context): String {
        val prefs = getPrefs(context)
        val explicit = prefs.getString(KEY_SESSION_STATE, null)
        val state = explicit ?: if (prefs.getBoolean(KEY_IS_ACTIVE, false)) STATE_RUNNING else STATE_IDLE

        if (state == STATE_RUNNING) {
            val endTime = prefs.getLong(KEY_SESSION_END_TIME_MS, 0L)
            val now = System.currentTimeMillis()
            if (endTime > 0L && now >= endTime) {
                return STATE_IDLE
            }
        }
        return state
    }

    /**
     * Focus Shield is ONLY active during an actively RUNNING session.
     * Returns false whenever paused, idle, or once endTimeMs has elapsed.
     */
    fun isShieldActive(context: Context): Boolean {
        val prefs = getPrefs(context)
        val explicitState = prefs.getString(KEY_SESSION_STATE, null)
        if (explicitState == STATE_PAUSED || explicitState == STATE_IDLE) {
            return false
        }
        val active = prefs.getBoolean(KEY_IS_ACTIVE, false)
        if (!active) return false

        val endTime = prefs.getLong(KEY_SESSION_END_TIME_MS, 0L)
        val now = System.currentTimeMillis()
        if (endTime > 0L && now >= endTime) {
            return false
        }
        return true
    }

    /**
     * Timer-free "Always-On App Blocking" has been retired in favor of Digital Wellbeing
     * app limits. Always returns false so Focus Shield only blocks during active Focus Timer runs.
     */
    fun isAlwaysOnBlockingEnabled(context: Context): Boolean {
        if (getPrefs(context).getBoolean(KEY_ALWAYS_ON_BLOCKING, false)) {
            getPrefs(context).edit().putBoolean(KEY_ALWAYS_ON_BLOCKING, false).apply()
        }
        return false
    }

    fun setAlwaysOnBlockingEnabled(context: Context, enabled: Boolean) {
        getPrefs(context).edit()
            .putBoolean(KEY_ALWAYS_ON_BLOCKING, false)
            .commit()
    }

    /** True only when an active Focus Timer session is running. */
    fun isAnyAppBlockingActive(context: Context): Boolean {
        return isShieldActive(context)
    }

    /** Ultra Focus Lock is retired; always returns false. */
    fun isUltraFocusLockActive(context: Context): Boolean {
        return false
    }

    fun isUltraFocusConfigured(context: Context): Boolean {
        if (getPrefs(context).getBoolean(KEY_ULTRA_FOCUS_MODE, false)) {
            getPrefs(context).edit().putBoolean(KEY_ULTRA_FOCUS_MODE, false).apply()
        }
        return false
    }

    fun getRemainingMs(context: Context): Long {
        val prefs = getPrefs(context)
        return when (getSessionState(context)) {
            STATE_RUNNING -> {
                val endTime = prefs.getLong(KEY_SESSION_END_TIME_MS, 0L)
                if (endTime <= 0L) 0L else (endTime - System.currentTimeMillis()).coerceAtLeast(0L)
            }
            STATE_PAUSED -> prefs.getLong(KEY_PAUSED_REMAINING_MS, 0L).coerceAtLeast(0L)
            else -> 0L
        }
    }

    fun getTotalDurationMs(context: Context): Long {
        return getPrefs(context).getLong(KEY_TOTAL_DURATION_MS, 0L).coerceAtLeast(0L)
    }

    fun getSessionType(context: Context): String {
        return getPrefs(context).getString(KEY_SESSION_TYPE, "focus") ?: "focus"
    }

    fun getStartedAtMs(context: Context): Long {
        return getPrefs(context).getLong(KEY_STARTED_AT_MS, 0L)
    }

    fun activateShield(
        context: Context,
        blockedPackages: Set<String>,
        endTimeMs: Long,
        strictMode: Boolean,
        sessionLabel: String,
        sessionId: String,
        ultraFocusMode: Boolean = false,
        totalDurationMs: Long = 0L,
        sessionType: String = "focus",
        startedAtMs: Long = System.currentTimeMillis()
    ) {
        val resolvedTotalMs = if (totalDurationMs > 0L) {
            totalDurationMs
        } else {
            (endTimeMs - System.currentTimeMillis()).coerceAtLeast(0L)
        }
        getPrefs(context).edit()
            .putString(KEY_SESSION_STATE, STATE_RUNNING)
            .putBoolean(KEY_IS_ACTIVE, true)
            .putBoolean(KEY_ULTRA_FOCUS_MODE, ultraFocusMode)
            .putStringSet(KEY_BLOCKED_PACKAGES, HashSet(blockedPackages))
            .putLong(KEY_SESSION_END_TIME_MS, endTimeMs)
            .putLong(KEY_PAUSED_REMAINING_MS, 0L)
            .putLong(KEY_TOTAL_DURATION_MS, resolvedTotalMs)
            .putString(KEY_SESSION_TYPE, sessionType)
            .putLong(KEY_STARTED_AT_MS, startedAtMs)
            .putBoolean(KEY_STRICT_MODE, strictMode)
            .putString(KEY_SESSION_LABEL, sessionLabel)
            .putString(KEY_SESSION_ID, sessionId)
            .putBoolean(KEY_COMPLETION_PENDING, false)
            .putInt(KEY_INTERRUPTION_COUNT, 0)
            .commit()
    }

    fun deactivateShield(context: Context) {
        getPrefs(context).edit()
            .putString(KEY_SESSION_STATE, STATE_IDLE)
            .putBoolean(KEY_IS_ACTIVE, false)
            .putBoolean(KEY_ULTRA_FOCUS_MODE, false)
            .putLong(KEY_SESSION_END_TIME_MS, 0L)
            .putLong(KEY_PAUSED_REMAINING_MS, 0L)
            .putLong(KEY_TOTAL_DURATION_MS, 0L)
            .putLong(KEY_STARTED_AT_MS, 0L)
            .commit()
    }

    fun pauseShield(context: Context, remainingMsOverride: Long? = null): Long {
        val prefs = getPrefs(context)
        val currentEnd = prefs.getLong(KEY_SESSION_END_TIME_MS, 0L)
        val computedRemaining = if (remainingMsOverride != null && remainingMsOverride > 0L) {
            remainingMsOverride
        } else if (currentEnd > 0L) {
            (currentEnd - System.currentTimeMillis()).coerceAtLeast(1000L)
        } else {
            prefs.getLong(KEY_PAUSED_REMAINING_MS, 0L).coerceAtLeast(0L)
        }
        prefs.edit()
            .putString(KEY_SESSION_STATE, STATE_PAUSED)
            .putBoolean(KEY_IS_ACTIVE, false)
            .putLong(KEY_PAUSED_REMAINING_MS, computedRemaining)
            .commit()
        return computedRemaining
    }

    fun resumeShield(context: Context, newEndTimeMs: Long) {
        getPrefs(context).edit()
            .putString(KEY_SESSION_STATE, STATE_RUNNING)
            .putBoolean(KEY_IS_ACTIVE, true)
            .putLong(KEY_SESSION_END_TIME_MS, newEndTimeMs)
            .putLong(KEY_PAUSED_REMAINING_MS, 0L)
            .commit()
    }

    fun markNativeCompletion(context: Context) {
        val prefs = getPrefs(context)
        val totalMs = prefs.getLong(KEY_TOTAL_DURATION_MS, 0L)
        val startedMs = prefs.getLong(KEY_STARTED_AT_MS, System.currentTimeMillis() - totalMs)
        val sessionType = prefs.getString(KEY_SESSION_TYPE, "focus") ?: "focus"
        val interruptions = prefs.getInt(KEY_INTERRUPTION_COUNT, 0)
        val ultra = prefs.getBoolean(KEY_ULTRA_FOCUS_MODE, false)
        val strict = prefs.getBoolean(KEY_STRICT_MODE, false)

        prefs.edit()
            .putString(KEY_SESSION_STATE, STATE_IDLE)
            .putBoolean(KEY_IS_ACTIVE, false)
            .putBoolean(KEY_ULTRA_FOCUS_MODE, false)
            .putLong(KEY_SESSION_END_TIME_MS, 0L)
            .putLong(KEY_PAUSED_REMAINING_MS, 0L)
            .putLong(KEY_TOTAL_DURATION_MS, 0L)
            .putLong(KEY_STARTED_AT_MS, 0L)
            .putBoolean(KEY_COMPLETION_PENDING, true)
            .putLong(KEY_COMPLETED_DURATION_MS, totalMs)
            .putLong(KEY_COMPLETED_STARTED_AT_MS, startedMs)
            .putString(KEY_COMPLETED_TYPE, sessionType)
            .putInt(KEY_COMPLETED_INTERRUPTIONS, interruptions)
            .putBoolean(KEY_COMPLETED_ULTRA, ultra)
            .putBoolean(KEY_COMPLETED_STRICT, strict)
            .commit()
    }

    fun isCompletionPending(context: Context): Boolean {
        return getPrefs(context).getBoolean(KEY_COMPLETION_PENDING, false)
    }

    fun consumePendingCompletion(context: Context): Map<String, Any>? {
        val prefs = getPrefs(context)
        if (!prefs.getBoolean(KEY_COMPLETION_PENDING, false)) return null
        val payload = mapOf<String, Any>(
            "durationSeconds" to (prefs.getLong(KEY_COMPLETED_DURATION_MS, 0L) / 1000L).toInt(),
            "startedAtMs" to prefs.getLong(KEY_COMPLETED_STARTED_AT_MS, 0L),
            "sessionType" to (prefs.getString(KEY_COMPLETED_TYPE, "focus") ?: "focus"),
            "interruptionCount" to prefs.getInt(KEY_COMPLETED_INTERRUPTIONS, 0),
            "ultraFocusMode" to prefs.getBoolean(KEY_COMPLETED_ULTRA, false),
            "strictMode" to prefs.getBoolean(KEY_COMPLETED_STRICT, false)
        )
        prefs.edit().putBoolean(KEY_COMPLETION_PENDING, false).commit()
        return payload
    }

    fun getBlockedPackages(context: Context): Set<String> {
        val raw = getPrefs(context).getStringSet(KEY_BLOCKED_PACKAGES, null)
        return raw?.toSet() ?: emptySet()
    }

    fun setBlockedPackages(context: Context, packages: Set<String>) {
        getPrefs(context).edit()
            .putStringSet(KEY_BLOCKED_PACKAGES, HashSet(packages))
            .commit()
    }

    fun getEndTimeMs(context: Context): Long {
        return getPrefs(context).getLong(KEY_SESSION_END_TIME_MS, 0L)
    }

    fun isStrictMode(context: Context): Boolean {
        return getPrefs(context).getBoolean(KEY_STRICT_MODE, false)
    }

    fun getSessionLabel(context: Context): String {
        return getPrefs(context).getString(KEY_SESSION_LABEL, "Deep Focus Session") ?: "Deep Focus Session"
    }

    fun getSessionId(context: Context): String {
        return getPrefs(context).getString(KEY_SESSION_ID, "") ?: ""
    }

    fun getInterruptionCount(context: Context): Int {
        return getPrefs(context).getInt(KEY_INTERRUPTION_COUNT, 0)
    }

    fun incrementInterruptionCount(context: Context): Int {
        val prefs = getPrefs(context)
        val current = prefs.getInt(KEY_INTERRUPTION_COUNT, 0) + 1
        prefs.edit().putInt(KEY_INTERRUPTION_COUNT, current).apply()
        return current
    }

    fun shouldThrottleInterruption(context: Context, packageName: String): Boolean {
        val prefs = getPrefs(context)
        val lastPkg = prefs.getString(KEY_LAST_INTERRUPTED_PACKAGE, null)
        val lastTime = prefs.getLong(KEY_LAST_INTERRUPTED_TIME, 0L)
        val now = System.currentTimeMillis()

        // Only debounce bursts within 350ms to absorb duplicate window event packets
        if (lastPkg == packageName && (now - lastTime) < 350L) {
            return true
        }

        prefs.edit()
            .putString(KEY_LAST_INTERRUPTED_PACKAGE, packageName)
            .putLong(KEY_LAST_INTERRUPTED_TIME, now)
            .apply()
        return false
    }
}
