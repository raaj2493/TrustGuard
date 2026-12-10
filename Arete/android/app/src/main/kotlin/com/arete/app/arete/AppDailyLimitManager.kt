package com.arete.app.arete

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Authoritative daily per-app usage & ReGain-style limit/session/emergency manager.
 *
 * - Reads exact today-only foreground usage from ScreenTimeHelper (UsageEvents from local midnight).
 * - Automatically seeds smart default daily limits for installed non-essential apps without
 *   overwriting user edits or removals.
 * - Drives the ReGain mindful prompt ("How long do you want to use this app?"),
 *   pre-limit reminders, full-day blocking ("The app is blocked"), and daily Emergency Uses.
 */
object AppDailyLimitManager {
    private const val PREF_NAME = "arete_app_daily_limits_prefs"
    private const val KEY_LIMITS_JSON = "app_limits_minutes_json"
    private const val KEY_PAUSED_LIMITS_JSON = "paused_app_limits_minutes_json"
    private const val KEY_CUSTOMIZED_PKGS_JSON = "customized_limit_packages_json"
    private const val KEY_ASK_OVERRIDE_JSON = "app_ask_before_open_override_json"
    private const val KEY_AUTO_LIMITS_ENABLED = "auto_limits_enabled_v2"
    private const val KEY_ASK_BEFORE_OPEN_DEFAULT = "ask_before_open_default_v2"
    private const val KEY_ASK_BEFORE_OPEN_SCOPE = "ask_before_open_scope_v1" // "distraction", "distraction_neutral", "all"
    private const val KEY_TOP_PILL_MODE = "top_pill_mode_v2" // "all", "limited", "off"
    private const val KEY_PRE_LIMIT_REMINDERS = "pre_limit_reminders_v2"
    private const val KEY_MAX_EMERGENCY_PER_DAY = "max_emergency_uses_per_day_v2"
    private const val KEY_EMERGENCY_DURATION_MINS = "emergency_duration_minutes_v2"

    // Date-scoped daily state
    private const val KEY_USAGE_DATE = "usage_date_key"
    private const val KEY_ACC_USAGE_MS_JSON = "acc_usage_ms_json"
    private const val KEY_EMERGENCY_USED_JSON = "emergency_used_today_json"
    private const val KEY_WARNED_MILESTONES_JSON = "warned_milestones_today_json"
    private const val KEY_ACTIVE_SESSIONS_JSON = "active_intentional_sessions_json"

    private val ESSENTIAL_PROTECTED_PACKAGES = setOf(
        "com.arete.app.arete",
        "com.android.systemui",
        "android",
        "com.android.settings",
        "com.google.android.dialer",
        "com.android.dialer",
        "com.samsung.android.dialer",
        "com.android.contacts",
        "com.google.android.contacts",
        "com.samsung.android.app.contacts",
        "com.android.phone",
        "com.android.server.telecom",
        "com.android.incallui",
        "com.google.android.apps.safetyhub",
        "com.google.android.packageinstaller",
        "com.android.packageinstaller",
        "com.google.android.permissioncontroller",
        "com.android.permissioncontroller",
        "com.google.android.inputmethod.latin",
        "com.android.inputmethod.latin",
        "com.samsung.android.honeyboard",
        "com.touchtype.swiftkey",
        "com.miui.securityinputmethod",
        "com.miui.securityadd",
        "com.miui.securitycenter",
        "com.miui.guardprovider",
        "com.miui.powerkeeper",
        "com.lbe.security.miui",
        "com.android.vending",
        "com.miui.home",
        "com.mi.android.globallauncher",
        "com.google.android.apps.nexuslauncher",
        "com.sec.android.app.launcher",
        "com.android.launcher",
        "com.android.launcher3",
        "com.oppo.launcher",
        "com.coloros.launcher",
        "com.oneplus.launcher",
        "com.vivo.launcher",
        "com.bbk.launcher2",
        "com.motorola.launcher3",
        "com.nothing.launcher",
        "com.huawei.android.launcher",
        "com.transsion.launcher",
        "com.transsion.hilauncher"
    )

    data class LimitCheckResult(
        val packageName: String,
        val appName: String,
        val usedSeconds: Int,
        val limitMinutes: Int
    )

    sealed class ForegroundDecision {
        object SystemOrEssential : ForegroundDecision()

        data class UnlimitedApp(
            val packageName: String,
            val appName: String,
            val usedSecondsToday: Int
        ) : ForegroundDecision()

        data class AskIntentionalDuration(
            val packageName: String,
            val appName: String,
            val usedSecondsToday: Int,
            val limitMinutes: Int,
            val remainingDailySeconds: Int,
            val previousSessionEndedMinutes: Int
        ) : ForegroundDecision()

        data class ActiveSessionAllowed(
            val packageName: String,
            val appName: String,
            val usedSecondsToday: Int,
            val limitMinutes: Int,
            val remainingDailySeconds: Int,
            val sessionRemainingSeconds: Int,
            val sessionChosenSeconds: Int,
            val warningMessage: String? = null
        ) : ForegroundDecision()

        data class DailyTrackedAllowed(
            val packageName: String,
            val appName: String,
            val usedSecondsToday: Int,
            val limitMinutes: Int,
            val remainingDailySeconds: Int,
            val warningMessage: String? = null
        ) : ForegroundDecision()

        data class ActiveEmergencyPass(
            val packageName: String,
            val appName: String,
            val usedSecondsToday: Int,
            val limitMinutes: Int,
            val emergencyRemainingSeconds: Int,
            val emergencyUsesRemaining: Int,
            val warningMessage: String? = null
        ) : ForegroundDecision()

        data class DailyLimitBlocked(
            val packageName: String,
            val appName: String,
            val usedSecondsToday: Int,
            val limitMinutes: Int,
            val emergencyUsesRemaining: Int,
            val maxEmergencyUses: Int,
            val emergencyDurationMinutes: Int
        ) : ForegroundDecision()
    }

    // Fallback live foreground tracking (used ONLY when Usage Access is not yet granted)
    @Volatile private var fallbackActivePkg: String? = null
    @Volatile private var fallbackActiveStartedAtMs: Long = 0L

    // Per-app active ReGain intentional sessions (persist across home presses / app switches until duration finishes)
    private data class ActiveAppSession(
        val chosenSeconds: Int,
        var elapsedMs: Long,
        var warnedMilestone: Boolean = false
    )

    private val activeSessionsByPkg = mutableMapOf<String, ActiveAppSession>()
    @Volatile private var sessionsLoadedFromPrefs: Boolean = false
    @Volatile private var activeTickPkg: String? = null
    @Volatile private var activeTickLastMs: Long = 0L
    @Volatile private var lastSessionsPersistMs: Long = 0L

    // Active temporary Emergency Pass state
    @Volatile private var emergencyPassPkg: String? = null
    @Volatile private var emergencyPassExpiresAtMs: Long = 0L
    @Volatile private var emergencyWarnedMilestone: Boolean = false

    @Volatile private var lastAutoSeedMs: Long = 0L

    private fun getPrefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)

    private fun todayDateKey(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    @Synchronized
    private fun ensureCurrentDateLocked(context: Context) {
        val prefs = getPrefs(context)
        val today = todayDateKey()
        val storedDate = prefs.getString(KEY_USAGE_DATE, null)
        if (storedDate != today) {
            prefs.edit()
                .putString(KEY_USAGE_DATE, today)
                .putString(KEY_ACC_USAGE_MS_JSON, "{}")
                .putString(KEY_EMERGENCY_USED_JSON, "{}")
                .putString(KEY_WARNED_MILESTONES_JSON, "[]")
                .putString(KEY_ACTIVE_SESSIONS_JSON, "{}")
                .apply()
            fallbackActiveStartedAtMs = if (fallbackActivePkg != null) System.currentTimeMillis() else 0L
            clearAllActiveSessionsLocked(context, persist = false)
            emergencyPassPkg = null
            emergencyPassExpiresAtMs = 0L
            emergencyWarnedMilestone = false
            ScreenTimeHelper.invalidateCache()
        } else if (!sessionsLoadedFromPrefs) {
            loadActiveSessionsLocked(context)
        }
    }

    // --- Global ReGain Config Getters & Setters ---

    fun isAutoLimitsEnabled(context: Context): Boolean =
        getPrefs(context).getBoolean(KEY_AUTO_LIMITS_ENABLED, true)

    fun setAutoLimitsEnabled(context: Context, enabled: Boolean) {
        getPrefs(context).edit().putBoolean(KEY_AUTO_LIMITS_ENABLED, enabled).apply()
        if (enabled) {
            ensureAutoLimitsSeeded(context, forceReseed = true)
        }
    }

    fun isAskBeforeOpenDefault(context: Context): Boolean =
        getPrefs(context).getBoolean(KEY_ASK_BEFORE_OPEN_DEFAULT, true)

    fun setAskBeforeOpenDefault(context: Context, enabled: Boolean) {
        getPrefs(context).edit().putBoolean(KEY_ASK_BEFORE_OPEN_DEFAULT, enabled).apply()
        if (!enabled) {
            synchronized(this) { clearAllActiveSessionsLocked(context, persist = true) }
        }
        LiveUsageOverlayController.recheckNow(context)
    }

    fun getAskBeforeOpenScope(context: Context): String =
        getPrefs(context).getString(KEY_ASK_BEFORE_OPEN_SCOPE, "distraction") ?: "distraction"

    fun setAskBeforeOpenScope(context: Context, scope: String) {
        val clean = when (scope.lowercase(Locale.ROOT)) {
            "distraction_neutral", "all" -> scope.lowercase(Locale.ROOT)
            else -> "distraction"
        }
        getPrefs(context).edit().putString(KEY_ASK_BEFORE_OPEN_SCOPE, clean).apply()
        synchronized(this) { clearAllActiveSessionsLocked(context, persist = true) }
        LiveUsageOverlayController.recheckNow(context)
    }

    fun matchesAskBeforeOpenScope(
        context: Context,
        packageName: String,
        appName: String = "",
        scope: String = getAskBeforeOpenScope(context)
    ): Boolean {
        if (scope == "all") return true
        val resolvedName = if (appName.isNotBlank()) appName else resolveAppLabel(context, packageName)
        val category = ScreenTimePreferences.getAppCategory(context, packageName, resolvedName)
        return when (scope) {
            "distraction" -> category == "distraction"
            "distraction_neutral" -> category == "distraction" || category == "neutral"
            else -> true
        }
    }

    fun getTopPillMode(context: Context): String =
        getPrefs(context).getString(KEY_TOP_PILL_MODE, "all") ?: "all"

    fun setTopPillMode(context: Context, mode: String) {
        val clean = when (mode.lowercase(Locale.ROOT)) {
            "limited", "off" -> mode.lowercase(Locale.ROOT)
            else -> "all"
        }
        getPrefs(context).edit().putString(KEY_TOP_PILL_MODE, clean).apply()
        LiveUsageOverlayController.recheckNow(context)
    }

    fun isPreLimitRemindersEnabled(context: Context): Boolean =
        getPrefs(context).getBoolean(KEY_PRE_LIMIT_REMINDERS, true)

    fun setPreLimitRemindersEnabled(context: Context, enabled: Boolean) {
        getPrefs(context).edit().putBoolean(KEY_PRE_LIMIT_REMINDERS, enabled).apply()
    }

    fun getMaxEmergencyUsesPerDay(context: Context): Int =
        getPrefs(context).getInt(KEY_MAX_EMERGENCY_PER_DAY, 3).coerceIn(0, 10)

    fun setMaxEmergencyUsesPerDay(context: Context, count: Int) {
        getPrefs(context).edit().putInt(KEY_MAX_EMERGENCY_PER_DAY, count.coerceIn(0, 10)).apply()
    }

    fun getEmergencyDurationMinutes(context: Context): Int =
        getPrefs(context).getInt(KEY_EMERGENCY_DURATION_MINS, 2).coerceIn(1, 10)

    fun setEmergencyDurationMinutes(context: Context, minutes: Int) {
        getPrefs(context).edit().putInt(KEY_EMERGENCY_DURATION_MINS, minutes.coerceIn(1, 10)).apply()
    }

    @Synchronized
    fun getAskOverrideMap(context: Context): MutableMap<String, Boolean> {
        val raw = getPrefs(context).getString(KEY_ASK_OVERRIDE_JSON, "{}") ?: "{}"
        val out = mutableMapOf<String, Boolean>()
        try {
            val obj = JSONObject(raw)
            val keys = obj.keys()
            while (keys.hasNext()) {
                val k = keys.next()
                out[k] = obj.optBoolean(k, true)
            }
        } catch (_: Throwable) {}
        return out
    }

    fun shouldAskBeforeOpen(context: Context, packageName: String): Boolean {
        val overrides = getAskOverrideMap(context)
        val override = overrides[packageName]
        if (override != null) return override
        if (!isAskBeforeOpenDefault(context)) return false
        return matchesAskBeforeOpenScope(context, packageName)
    }

    @Synchronized
    fun setAppAskBeforeOpen(context: Context, packageName: String, ask: Boolean?) {
        if (packageName.isBlank()) return
        val map = getAskOverrideMap(context)
        if (ask == null) {
            map.remove(packageName)
        } else {
            map[packageName] = ask
        }
        val obj = JSONObject()
        for ((k, v) in map) obj.put(k, v)
        getPrefs(context).edit().putString(KEY_ASK_OVERRIDE_JSON, obj.toString()).apply()
        if (ask == false) {
            clearSessionForPackage(context, packageName)
        }
        LiveUsageOverlayController.recheckNow(context)
    }

    // --- Essential & Banking Safety Checks ---

    fun isProtectedSystemOrUpi(context: Context, packageName: String?): Boolean {
        if (packageName.isNullOrBlank()) return true
        if (ESSENTIAL_PROTECTED_PACKAGES.contains(packageName)) return true
        return PaymentSafetyHelper.isProtectedSystemOrUpi(context, packageName)
    }

    fun isBankingOrUpiApp(packageName: String): Boolean =
        PaymentSafetyHelper.isBankingOrUpiApp(packageName)

    private fun isEssentialUtilitySkippedFromAutoLimit(
        context: Context,
        packageName: String,
        appName: String
    ): Boolean {
        if (isProtectedSystemOrUpi(context, packageName)) return true
        val p = packageName.lowercase(Locale.ROOT)
        val n = appName.lowercase(Locale.ROOT)
        if (p.contains("deskclock") || p.contains(".clock") || p.contains("alarm") ||
            p.contains("camera") || p.contains("calculator") || p.contains("calendar") ||
            p.contains("documentsui") || p.contains("filemanager") ||
            p.contains("authenticator") || p.contains("emergency") ||
            p.contains("com.google.android.apps.maps") || p.contains("messaging") ||
            p.contains(".mms") || p == "com.android.vending" ||
            p.contains("findmydevice") || p.contains("weather")
        ) {
            return true
        }
        return n == "clock" || n == "camera" || n == "calculator" ||
            n == "contacts" || n == "phone" || n == "messages" ||
            n == "settings" || n == "files" || n == "calendar"
    }

    private fun isGameApp(pkg: String, appName: String, appInfo: ApplicationInfo?): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            appInfo?.category == ApplicationInfo.CATEGORY_GAME
        ) {
            return true
        }
        @Suppress("DEPRECATION")
        if (appInfo != null && (appInfo.flags and ApplicationInfo.FLAG_IS_GAME) != 0) {
            return true
        }
        val p = pkg.lowercase(Locale.ROOT)
        val n = appName.lowercase(Locale.ROOT)
        return p.contains("game") || p.contains("pubg") || p.contains("imobile") ||
            p.contains("freefire") || p.contains("supercell") || p.contains("clash") ||
            p.contains("tencent") || p.contains("krafton") || p.contains("garena") ||
            p.contains("roblox") || p.contains("mojang") || p.contains("minecraft") ||
            p.contains("ludo") || p.contains("chess") || p.contains("candycrush") ||
            n.contains("game") || n.contains("ludo") || n.contains("chess") ||
            n.contains("bgmi") || n.contains("free fire")
    }

    private fun smartDefaultMinutesForApp(
        context: Context,
        pkg: String,
        appName: String,
        appInfo: ApplicationInfo?
    ): Int {
        if (isEssentialUtilitySkippedFromAutoLimit(context, pkg, appName)) return 0
        val p = pkg.lowercase(Locale.ROOT)
        val n = appName.lowercase(Locale.ROOT)

        // Social media & short-form video -> 45m
        if (p.contains("instagram") || p.contains("facebook") || p.contains("twitter") ||
            p.contains("zhiliaoapp") || p.contains("musically") || p.contains("trill") ||
            p.contains("snapchat") || p.contains("reddit") || p.contains("pinterest") ||
            p.contains("sharechat") || p.contains("moj") || p.contains("josh") ||
            p.contains("barcelona") || p.contains("threads") ||
            n.contains("instagram") || n.contains("tiktok") || n.contains("snapchat") ||
            n.contains("facebook")
        ) {
            return 45
        }

        // Games -> 60m
        if (isGameApp(pkg, appName, appInfo)) {
            return 60
        }

        // Video streaming & entertainment -> 60m
        if (p.contains("youtube") || p.contains("netflix") || p.contains("amazon.avod") ||
            p.contains("hotstar") || p.contains("jiocinema") || p.contains("sonyliv") ||
            p.contains("zee5") || p.contains("mxplayer") || p.contains("twitch") ||
            n.contains("youtube") || n.contains("netflix") || n.contains("prime video")
        ) {
            return 60
        }

        // Messaging -> 90m
        if (p.contains("whatsapp") || p.contains("telegram") || p.contains("discord") ||
            p.contains("signal") || p.contains("orca") || p.contains("viber") ||
            n.contains("whatsapp") || n.contains("telegram")
        ) {
            return 90
        }

        // Music -> 120m
        if (p.contains("spotify") || p.contains("music") || p.contains("jiosaavn") ||
            p.contains("gaana") || p.contains("wynk")
        ) {
            return 120
        }

        // Browsers, shopping & all other non-essential launchable apps -> 60m
        return 60
    }

    @Synchronized
    private fun getCustomizedPackagesLocked(context: Context): MutableSet<String> {
        val raw = getPrefs(context).getString(KEY_CUSTOMIZED_PKGS_JSON, "[]") ?: "[]"
        val out = mutableSetOf<String>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val s = arr.optString(i, "")
                if (s.isNotBlank()) out.add(s)
            }
        } catch (_: Throwable) {}
        return out
    }

    @Synchronized
    private fun saveCustomizedPackagesLocked(context: Context, pkgs: Set<String>) {
        val arr = JSONArray()
        for (p in pkgs) arr.put(p)
        getPrefs(context).edit().putString(KEY_CUSTOMIZED_PKGS_JSON, arr.toString()).apply()
    }

    @Synchronized
    private fun saveLimitsMapLocked(context: Context, map: Map<String, Int>) {
        val json = JSONObject()
        for ((pkg, mins) in map) {
            if (pkg.isNotBlank() && mins > 0) {
                json.put(pkg, mins)
            }
        }
        getPrefs(context).edit().putString(KEY_LIMITS_JSON, json.toString()).apply()
    }

    @Synchronized
    fun getAllConfiguredLimits(context: Context): Map<String, Int> {
        val raw = getPrefs(context).getString(KEY_LIMITS_JSON, "{}") ?: "{}"
        val out = mutableMapOf<String, Int>()
        try {
            val obj = JSONObject(raw)
            val keys = obj.keys()
            while (keys.hasNext()) {
                val pkg = keys.next()
                val mins = obj.optInt(pkg, 0)
                if (pkg.isNotBlank() && mins > 0 && !isProtectedSystemOrUpi(context, pkg)) {
                    out[pkg] = mins
                }
            }
        } catch (_: Throwable) {}
        return out
    }

    fun getConfiguredLimitMinutes(context: Context, packageName: String): Int {
        if (packageName.isBlank() || isProtectedSystemOrUpi(context, packageName)) return 0
        return getAllConfiguredLimits(context)[packageName] ?: 0
    }

    fun hasAnyConfiguredLimit(context: Context): Boolean =
        getAllConfiguredLimits(context).isNotEmpty()

    @Synchronized
    private fun getPausedLimitsMapLocked(context: Context): MutableMap<String, Int> {
        val raw = getPrefs(context).getString(KEY_PAUSED_LIMITS_JSON, "{}") ?: "{}"
        val out = mutableMapOf<String, Int>()
        try {
            val obj = JSONObject(raw)
            val keys = obj.keys()
            while (keys.hasNext()) {
                val pkg = keys.next()
                val mins = obj.optInt(pkg, 0)
                if (pkg.isNotBlank() && mins > 0) {
                    out[pkg] = mins
                }
            }
        } catch (_: Throwable) {}
        return out
    }

    @Synchronized
    private fun savePausedLimitsMapLocked(context: Context, map: Map<String, Int>) {
        val obj = JSONObject()
        for ((pkg, mins) in map) {
            if (pkg.isNotBlank() && mins > 0) {
                obj.put(pkg, mins)
            }
        }
        getPrefs(context).edit().putString(KEY_PAUSED_LIMITS_JSON, obj.toString()).apply()
    }

    @Synchronized
    fun setAppLimit(context: Context, packageName: String, limitMinutes: Int) {
        if (packageName.isBlank() || isProtectedSystemOrUpi(context, packageName)) return
        val current = getAllConfiguredLimits(context).toMutableMap()
        val paused = getPausedLimitsMapLocked(context)
        if (limitMinutes <= 0) {
            val previous = current.remove(packageName)
            if (previous != null && previous > 0) {
                paused[packageName] = previous
                savePausedLimitsMapLocked(context, paused)
            }
            clearSessionForPackage(context, packageName)
        } else {
            val clamped = limitMinutes.coerceIn(1, 720)
            current[packageName] = clamped
            paused.remove(packageName)
            savePausedLimitsMapLocked(context, paused)
        }
        saveLimitsMapLocked(context, current)

        val customized = getCustomizedPackagesLocked(context)
        customized.add(packageName)
        saveCustomizedPackagesLocked(context, customized)

        FocusShieldAccessibilityService.instance?.onAppLimitsChanged()
        LiveUsageOverlayController.recheckNow(context)
    }

    @Synchronized
    fun removeAppLimit(context: Context, packageName: String) {
        setAppLimit(context, packageName, 0)
    }

    /**
     * Quick ON/OFF guard toggle for any individual app while preserving its
     * configured minutes when paused and restoring them cleanly when turned back ON.
     */
    @Synchronized
    fun toggleAppLimitEnabled(context: Context, packageName: String, enabled: Boolean) {
        if (packageName.isBlank() || isProtectedSystemOrUpi(context, packageName)) return
        if (!enabled) {
            setAppLimit(context, packageName, 0)
            return
        }
        val current = getConfiguredLimitMinutes(context, packageName)
        if (current > 0) return

        val paused = getPausedLimitsMapLocked(context)[packageName] ?: 0
        val appName = resolveAppLabel(context, packageName)
        val appInfo = try {
            context.packageManager.getApplicationInfo(packageName, 0)
        } catch (_: Throwable) {
            null
        }
        val restored = when {
            paused > 0 -> paused
            else -> smartDefaultMinutesForApp(context, packageName, appName, appInfo).coerceAtLeast(30)
        }
        setAppLimit(context, packageName, restored)
    }

    /**
     * Automatically assigns smart default limits for all non-essential launchable apps
     * that the user has not customized or removed.
     */
    fun ensureAutoLimitsSeeded(
        context: Context,
        forceReseed: Boolean = false,
        overwriteCustomized: Boolean = false
    ) {
        if (!overwriteCustomized && !isAutoLimitsEnabled(context)) return
        val now = System.currentTimeMillis()
        if (!forceReseed && !overwriteCustomized && (now - lastAutoSeedMs) < 60_000L) return
        lastAutoSeedMs = now

        val appCtx = context.applicationContext
        val pm = appCtx.packageManager
        val launchable = discoverLaunchableApps(appCtx)

        synchronized(this) {
            val limits = if (overwriteCustomized) mutableMapOf() else getAllConfiguredLimits(appCtx).toMutableMap()
            val customized = if (overwriteCustomized) mutableSetOf() else getCustomizedPackagesLocked(appCtx)
            var changed = overwriteCustomized

            for ((pkg, entry) in launchable) {
                if (isProtectedSystemOrUpi(appCtx, pkg)) continue
                if (!overwriteCustomized && (limits.containsKey(pkg) || customized.contains(pkg))) {
                    continue
                }
                val suggested = smartDefaultMinutesForApp(appCtx, pkg, entry.first, entry.second)
                if (suggested > 0) {
                    limits[pkg] = suggested
                    changed = true
                }
            }

            if (changed) {
                saveLimitsMapLocked(appCtx, limits)
                if (overwriteCustomized) {
                    saveCustomizedPackagesLocked(appCtx, emptySet())
                }
                FocusShieldAccessibilityService.instance?.onAppLimitsChanged()
                LiveUsageOverlayController.recheckNow(appCtx)
            }
        }
    }

    // --- Emergency Use Tracking ---

    @Synchronized
    private fun getEmergencyUsedMapLocked(context: Context): MutableMap<String, Int> {
        ensureCurrentDateLocked(context)
        val raw = getPrefs(context).getString(KEY_EMERGENCY_USED_JSON, "{}") ?: "{}"
        val out = mutableMapOf<String, Int>()
        try {
            val obj = JSONObject(raw)
            val keys = obj.keys()
            while (keys.hasNext()) {
                val k = keys.next()
                val v = obj.optInt(k, 0)
                if (v > 0) out[k] = v
            }
        } catch (_: Throwable) {}
        return out
    }

    @Synchronized
    fun getEmergencyUsesToday(context: Context, packageName: String): Int =
        getEmergencyUsedMapLocked(context)[packageName] ?: 0

    @Synchronized
    fun getEmergencyUsesRemaining(context: Context, packageName: String): Int {
        val max = getMaxEmergencyUsesPerDay(context)
        val used = getEmergencyUsesToday(context, packageName)
        return (max - used).coerceAtLeast(0)
    }

    @Synchronized
    fun grantEmergencyPass(context: Context, packageName: String): Long {
        ensureCurrentDateLocked(context)
        val max = getMaxEmergencyUsesPerDay(context)
        val map = getEmergencyUsedMapLocked(context)
        val used = map[packageName] ?: 0
        if (used >= max) return 0L

        map[packageName] = used + 1
        val obj = JSONObject()
        for ((k, v) in map) obj.put(k, v)
        getPrefs(context).edit().putString(KEY_EMERGENCY_USED_JSON, obj.toString()).apply()

        val durationMs = getEmergencyDurationMinutes(context) * 60_000L
        val expiresAt = System.currentTimeMillis() + durationMs
        emergencyPassPkg = packageName
        emergencyPassExpiresAtMs = expiresAt
        emergencyWarnedMilestone = false
        clearSessionForPackage(context, packageName)
        return expiresAt
    }

    // --- Pre-Limit Daily Warning Milestones ---

    @Synchronized
    private fun hasDailyWarningFiredLocked(context: Context, key: String): Boolean {
        ensureCurrentDateLocked(context)
        val raw = getPrefs(context).getString(KEY_WARNED_MILESTONES_JSON, "[]") ?: "[]"
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                if (arr.optString(i, "") == key) return true
            }
        } catch (_: Throwable) {}
        return false
    }

    @Synchronized
    private fun markDailyWarningFiredLocked(context: Context, key: String) {
        ensureCurrentDateLocked(context)
        val raw = getPrefs(context).getString(KEY_WARNED_MILESTONES_JSON, "[]") ?: "[]"
        val list = mutableSetOf<String>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val s = arr.optString(i, "")
                if (s.isNotBlank()) list.add(s)
            }
        } catch (_: Throwable) {}
        if (list.add(key)) {
            val out = JSONArray()
            for (s in list) out.put(s)
            getPrefs(context).edit().putString(KEY_WARNED_MILESTONES_JSON, out.toString()).apply()
        }
    }

    // --- Intentional Session Controls (Per-App Persistent Budget) ---

    @Synchronized
    private fun loadActiveSessionsLocked(context: Context) {
        sessionsLoadedFromPrefs = true
        activeSessionsByPkg.clear()
        val raw = getPrefs(context).getString(KEY_ACTIVE_SESSIONS_JSON, "{}") ?: "{}"
        try {
            val obj = JSONObject(raw)
            val keys = obj.keys()
            while (keys.hasNext()) {
                val pkg = keys.next()
                val item = obj.optJSONObject(pkg) ?: continue
                val chosenSec = item.optInt("chosenSeconds", 0)
                val elapsedMs = item.optLong("elapsedMs", 0L).coerceAtLeast(0L)
                val warned = item.optBoolean("warnedMilestone", false)
                if (pkg.isNotBlank() && chosenSec > 0 && elapsedMs < chosenSec * 1000L) {
                    activeSessionsByPkg[pkg] = ActiveAppSession(
                        chosenSeconds = chosenSec,
                        elapsedMs = elapsedMs,
                        warnedMilestone = warned
                    )
                }
            }
        } catch (_: Throwable) {}
    }

    @Synchronized
    private fun saveActiveSessionsLocked(context: Context, force: Boolean = false) {
        val now = System.currentTimeMillis()
        if (!force && (now - lastSessionsPersistMs) < 5_000L) return
        lastSessionsPersistMs = now
        val obj = JSONObject()
        for ((pkg, session) in activeSessionsByPkg) {
            if (session.chosenSeconds > 0 && session.elapsedMs < session.chosenSeconds * 1000L) {
                val item = JSONObject().apply {
                    put("chosenSeconds", session.chosenSeconds)
                    put("elapsedMs", session.elapsedMs)
                    put("warnedMilestone", session.warnedMilestone)
                }
                obj.put(pkg, item)
            }
        }
        getPrefs(context).edit().putString(KEY_ACTIVE_SESSIONS_JSON, obj.toString()).apply()
    }

    @Synchronized
    fun startIntentionalSession(context: Context, packageName: String, chosenMinutes: Int) {
        ensureCurrentDateLocked(context)
        val limitMins = getConfiguredLimitMinutes(context, packageName)
        val usedMs = getTodayUsedMs(context, packageName, forceRefresh = true)
        val remainingSec = if (limitMins > 0) {
            ((limitMins * 60_000L - usedMs) / 1000L).toInt().coerceAtLeast(1)
        } else {
            chosenMinutes * 60
        }
        val chosenSec = (chosenMinutes * 60).coerceIn(30, remainingSec.coerceAtLeast(30))
        val now = System.currentTimeMillis()

        activeSessionsByPkg[packageName] = ActiveAppSession(
            chosenSeconds = chosenSec,
            elapsedMs = 0L,
            warnedMilestone = false
        )
        activeTickPkg = packageName
        activeTickLastMs = now
        saveActiveSessionsLocked(context, force = true)
    }

    @Synchronized
    private fun clearAllActiveSessionsLocked(context: Context, persist: Boolean) {
        activeSessionsByPkg.clear()
        activeTickPkg = null
        activeTickLastMs = 0L
        if (persist) {
            saveActiveSessionsLocked(context, force = true)
        }
    }

    @Synchronized
    fun clearSessionForPackage(context: Context, packageName: String) {
        if (activeSessionsByPkg.remove(packageName) != null) {
            if (activeTickPkg == packageName) {
                activeTickPkg = null
                activeTickLastMs = 0L
            }
            saveActiveSessionsLocked(context, force = true)
        }
    }

    @Synchronized
    fun onScreenOff(context: Context) {
        flushFallbackSessionLocked(context)
        fallbackActivePkg = null
        fallbackActiveStartedAtMs = 0L
        // Pause countdown cleanly without deleting remaining chosen session duration
        activeTickPkg = null
        activeTickLastMs = 0L
        saveActiveSessionsLocked(context, force = true)
    }

    // --- Fallback Usage Tracking (strictly when Usage Access is NOT granted) ---

    @Synchronized
    fun onForegroundTransition(context: Context, newPackage: String?) {
        val now = System.currentTimeMillis()
        ensureCurrentDateLocked(context)

        if (!isUsageStatsPermissionGranted(context) && ScreenTimeHelper.isDeviceAwakeAndUnlocked(context)) {
            val prev = fallbackActivePkg
            val started = fallbackActiveStartedAtMs
            if (!prev.isNullOrBlank() && started > 0L && prev != newPackage) {
                val deltaMs = (now - started).coerceIn(0L, 60 * 60_000L)
                if (deltaMs > 250L && !isProtectedSystemOrUpi(context, prev)) {
                    addFallbackAccumulatedUsageLocked(context, prev, deltaMs)
                }
            }
            if (!newPackage.isNullOrBlank() && !isProtectedSystemOrUpi(context, newPackage)) {
                if (prev != newPackage) {
                    fallbackActivePkg = newPackage
                    fallbackActiveStartedAtMs = now
                }
            } else {
                fallbackActivePkg = null
                fallbackActiveStartedAtMs = 0L
            }
        } else {
            fallbackActivePkg = null
            fallbackActiveStartedAtMs = 0L
        }

        // Only pause ticking when switching away (keep remaining minutes intact for Home/reopen)
        if (activeTickPkg != null && activeTickPkg != newPackage) {
            activeTickPkg = null
            activeTickLastMs = 0L
            saveActiveSessionsLocked(context, force = true)
        }
    }

    @Synchronized
    private fun flushFallbackSessionLocked(context: Context) {
        if (isUsageStatsPermissionGranted(context)) {
            fallbackActivePkg = null
            fallbackActiveStartedAtMs = 0L
            return
        }
        val now = System.currentTimeMillis()
        ensureCurrentDateLocked(context)
        val pkg = fallbackActivePkg ?: return
        val started = fallbackActiveStartedAtMs
        if (started > 0L && !isProtectedSystemOrUpi(context, pkg) && ScreenTimeHelper.isDeviceAwakeAndUnlocked(context)) {
            val deltaMs = (now - started).coerceIn(0L, 60 * 60_000L)
            if (deltaMs >= 1000L) {
                addFallbackAccumulatedUsageLocked(context, pkg, deltaMs)
                fallbackActiveStartedAtMs = now
            }
        }
    }

    fun flushActiveSession(context: Context) {
        synchronized(this) {
            flushFallbackSessionLocked(context)
        }
    }

    private fun getFallbackUsageMapLocked(context: Context): MutableMap<String, Long> {
        ensureCurrentDateLocked(context)
        val raw = getPrefs(context).getString(KEY_ACC_USAGE_MS_JSON, "{}") ?: "{}"
        val map = mutableMapOf<String, Long>()
        try {
            val obj = JSONObject(raw)
            val keys = obj.keys()
            while (keys.hasNext()) {
                val pkg = keys.next()
                val ms = obj.optLong(pkg, 0L)
                if (ms > 0L) map[pkg] = ms
            }
        } catch (_: Throwable) {}
        return map
    }

    private fun addFallbackAccumulatedUsageLocked(context: Context, packageName: String, deltaMs: Long) {
        val map = getFallbackUsageMapLocked(context)
        map[packageName] = (map[packageName] ?: 0L) + deltaMs
        val obj = JSONObject()
        for ((k, v) in map) obj.put(k, v)
        getPrefs(context).edit().putString(KEY_ACC_USAGE_MS_JSON, obj.toString()).apply()
    }

    fun isUsageStatsPermissionGranted(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    @Synchronized
    fun getTodayUsedMs(context: Context, packageName: String, forceRefresh: Boolean = false): Long {
        if (packageName.isBlank() || ScreenTimeHelper.isExcluded(context, packageName)) return 0L
        ensureCurrentDateLocked(context)
        if (isUsageStatsPermissionGranted(context)) {
            return ScreenTimeHelper.getPackageUsedMsToday(context, packageName, forceRefresh)
        }
        flushFallbackSessionLocked(context)
        val accMs = getFallbackUsageMapLocked(context)[packageName] ?: 0L
        val pendingDelta = if (fallbackActivePkg == packageName &&
            fallbackActiveStartedAtMs > 0L &&
            ScreenTimeHelper.isDeviceAwakeAndUnlocked(context)
        ) {
            (System.currentTimeMillis() - fallbackActiveStartedAtMs).coerceIn(0L, 60 * 60_000L)
        } else 0L
        return accMs + pendingDelta
    }

    fun checkAppLimitExceeded(context: Context, packageName: String): LimitCheckResult? {
        if (packageName.isBlank() || isProtectedSystemOrUpi(context, packageName)) return null
        val limitMins = getConfiguredLimitMinutes(context, packageName)
        if (limitMins <= 0) return null
        val usedMs = getTodayUsedMs(context, packageName, forceRefresh = false)
        if (usedMs >= limitMins * 60_000L) {
            val label = resolveAppLabel(context, packageName)
            return LimitCheckResult(
                packageName = packageName,
                appName = label,
                usedSeconds = (usedMs / 1000L).toInt(),
                limitMinutes = limitMins
            )
        }
        return null
    }

    /**
     * Evaluates the ReGain state machine for the current foreground window and updates
     * intentional session countdowns and pre-limit warning milestones.
     */
    @Synchronized
    fun evaluateForegroundApp(
        context: Context,
        packageName: String?,
        activityClassName: String? = null,
        isOverlayBlockingCurrently: Boolean = false
    ): ForegroundDecision {
        ensureCurrentDateLocked(context)
        val now = System.currentTimeMillis()

        if (packageName.isNullOrBlank() ||
            isProtectedSystemOrUpi(context, packageName) ||
            PaymentSafetyHelper.isPaymentOrUpiContext(packageName, activityClassName)
        ) {
            if (activeTickPkg != null) {
                activeTickPkg = null
                activeTickLastMs = 0L
                saveActiveSessionsLocked(context, force = true)
            }
            return ForegroundDecision.SystemOrEssential
        }

        // Never interrupt an active VoIP/Call screen (e.g. WhatsApp/Telegram incoming call)
        val clsLower = activityClassName?.lowercase(Locale.ROOT) ?: ""
        if (clsLower.contains("voip") || clsLower.contains("incall") || clsLower.contains("callactivity")) {
            return ForegroundDecision.SystemOrEssential
        }

        if (activeTickPkg != null && activeTickPkg != packageName) {
            activeTickPkg = null
            activeTickLastMs = 0L
            saveActiveSessionsLocked(context, force = true)
        }

        val awakeUnlocked = ScreenTimeHelper.isDeviceAwakeAndUnlocked(context)
        val usedMs = getTodayUsedMs(context, packageName, forceRefresh = false)
        val usedSec = (usedMs / 1000L).toInt()
        val appName = resolveAppLabel(context, packageName)
        val limitMins = getConfiguredLimitMinutes(context, packageName)

        if (limitMins <= 0) {
            return ForegroundDecision.UnlimitedApp(
                packageName = packageName,
                appName = appName,
                usedSecondsToday = usedSec
            )
        }

        val limitSec = limitMins * 60
        val remainingDailySec = (limitSec - usedSec).coerceAtLeast(0)
        val remindersOn = isPreLimitRemindersEnabled(context)

        // Case 1: Daily Limit Reached
        if (remainingDailySec <= 0) {
            if (emergencyPassPkg == packageName && now < emergencyPassExpiresAtMs) {
                val remEmergencySec = ((emergencyPassExpiresAtMs - now + 999L) / 1000L).toInt().coerceAtLeast(1)
                var warningMsg: String? = null
                if (remindersOn && !emergencyWarnedMilestone && remEmergencySec <= 30) {
                    emergencyWarnedMilestone = true
                    warningMsg = "⏳ ${remEmergencySec}s left in Emergency Use for $appName"
                    AreteNotificationHelper.showLimitWarningNotification(
                        context = context,
                        title = "Emergency Use Ending Soon • $appName",
                        message = warningMsg,
                        notifId = 9101
                    )
                }
                return ForegroundDecision.ActiveEmergencyPass(
                    packageName = packageName,
                    appName = appName,
                    usedSecondsToday = usedSec,
                    limitMinutes = limitMins,
                    emergencyRemainingSeconds = remEmergencySec,
                    emergencyUsesRemaining = getEmergencyUsesRemaining(context, packageName),
                    warningMessage = warningMsg
                )
            }
            if (emergencyPassPkg == packageName && now >= emergencyPassExpiresAtMs) {
                emergencyPassPkg = null
                emergencyPassExpiresAtMs = 0L
                emergencyWarnedMilestone = false
            }
            return ForegroundDecision.DailyLimitBlocked(
                packageName = packageName,
                appName = appName,
                usedSecondsToday = usedSec,
                limitMinutes = limitMins,
                emergencyUsesRemaining = getEmergencyUsesRemaining(context, packageName),
                maxEmergencyUses = getMaxEmergencyUsesPerDay(context),
                emergencyDurationMinutes = getEmergencyDurationMinutes(context)
            )
        }

        // Case 2: Daily Budget Remains — Check ReGain Intentional Session Prompt
        if (shouldAskBeforeOpen(context, packageName)) {
            val activeSession = activeSessionsByPkg[packageName]
            if (activeSession != null) {
                // Continue active intentional session across Home presses & app switches until chosen minutes complete
                if (awakeUnlocked && !isOverlayBlockingCurrently) {
                    if (activeTickPkg == packageName && activeTickLastMs > 0L) {
                        val delta = (now - activeTickLastMs).coerceIn(0L, 4_000L)
                        activeSession.elapsedMs += delta
                    }
                    activeTickPkg = packageName
                    activeTickLastMs = now
                    saveActiveSessionsLocked(context, force = false)
                } else if (activeTickPkg == packageName) {
                    activeTickPkg = null
                    activeTickLastMs = 0L
                }

                val elapsedSec = (activeSession.elapsedMs / 1000L).toInt()
                val rawSessionRem = (activeSession.chosenSeconds - elapsedSec).coerceAtLeast(0)
                val sessionRemSec = minOf(rawSessionRem, remainingDailySec)

                if (sessionRemSec <= 0) {
                    val completedMin = ((activeSession.chosenSeconds + 59) / 60).coerceAtLeast(1)
                    activeSessionsByPkg.remove(packageName)
                    if (activeTickPkg == packageName) {
                        activeTickPkg = null
                        activeTickLastMs = 0L
                    }
                    saveActiveSessionsLocked(context, force = true)
                    return ForegroundDecision.AskIntentionalDuration(
                        packageName = packageName,
                        appName = appName,
                        usedSecondsToday = usedSec,
                        limitMinutes = limitMins,
                        remainingDailySeconds = remainingDailySec,
                        previousSessionEndedMinutes = completedMin
                    )
                }

                // Pre-session & pre-daily warnings
                var warningMsg: String? = null
                if (remindersOn) {
                    val sessionWarnThreshold = if (activeSession.chosenSeconds >= 180) 60 else 30
                    if (!activeSession.warnedMilestone && sessionRemSec <= sessionWarnThreshold) {
                        activeSession.warnedMilestone = true
                        saveActiveSessionsLocked(context, force = true)
                        val remLabel = if (sessionRemSec >= 60) "1 min" else "${sessionRemSec}s"
                        warningMsg = "⏳ $remLabel left in $appName session (${formatCompactSec(remainingDailySec)} left today)"
                        AreteNotificationHelper.showLimitWarningNotification(
                            context = context,
                            title = "$appName Session Ending Soon",
                            message = warningMsg,
                            notifId = 9102
                        )
                    } else {
                        warningMsg = checkDailyMilestoneWarningLocked(
                            context = context,
                            pkg = packageName,
                            appName = appName,
                            limitMinutes = limitMins,
                            remainingDailySec = remainingDailySec
                        )
                    }
                }

                return ForegroundDecision.ActiveSessionAllowed(
                    packageName = packageName,
                    appName = appName,
                    usedSecondsToday = usedSec,
                    limitMinutes = limitMins,
                    remainingDailySeconds = remainingDailySec,
                    sessionRemainingSeconds = sessionRemSec,
                    sessionChosenSeconds = activeSession.chosenSeconds,
                    warningMessage = warningMsg
                )
            } else {
                // Ask "How long do you want to use this app?" before allowing entry
                return ForegroundDecision.AskIntentionalDuration(
                    packageName = packageName,
                    appName = appName,
                    usedSecondsToday = usedSec,
                    limitMinutes = limitMins,
                    remainingDailySeconds = remainingDailySec,
                    previousSessionEndedMinutes = 0
                )
            }
        }

        // Case 3: Direct daily limit tracking without ask-first prompt
        val dailyWarn = if (remindersOn) {
            checkDailyMilestoneWarningLocked(context, packageName, appName, limitMins, remainingDailySec)
        } else null

        return ForegroundDecision.DailyTrackedAllowed(
            packageName = packageName,
            appName = appName,
            usedSecondsToday = usedSec,
            limitMinutes = limitMins,
            remainingDailySeconds = remainingDailySec,
            warningMessage = dailyWarn
        )
    }

    private fun checkDailyMilestoneWarningLocked(
        context: Context,
        pkg: String,
        appName: String,
        limitMinutes: Int,
        remainingDailySec: Int
    ): String? {
        if (limitMinutes >= 15 && remainingDailySec in 61..300) {
            val key = "$pkg:5m"
            if (!hasDailyWarningFiredLocked(context, key)) {
                markDailyWarningFiredLocked(context, key)
                val minsLeft = ((remainingDailySec + 59) / 60).coerceIn(2, 5)
                val msg = "⚠️ Only ${minsLeft}m left in today's $appName limit"
                AreteNotificationHelper.showLimitWarningNotification(
                    context = context,
                    title = "$appName Daily Limit Alert",
                    message = msg,
                    notifId = 9103
                )
                return msg
            }
        }
        if (limitMinutes >= 3 && remainingDailySec in 1..60) {
            val key = "$pkg:1m"
            if (!hasDailyWarningFiredLocked(context, key)) {
                markDailyWarningFiredLocked(context, key)
                val msg = "⚠️ Less than 1 min left today on $appName!"
                AreteNotificationHelper.showLimitWarningNotification(
                    context = context,
                    title = "$appName Daily Limit Almost Up",
                    message = msg,
                    notifId = 9104
                )
                return msg
            }
        }
        return null
    }

    private fun formatCompactSec(sec: Int): String {
        val m = (sec / 60).coerceAtLeast(0)
        val h = m / 60
        val remM = m % 60
        return when {
            h > 0 && remM > 0 -> "${h}h ${remM}m"
            h > 0 -> "${h}h"
            m > 0 -> "${m}m"
            else -> "${sec}s"
        }
    }

    private fun discoverLaunchableApps(context: Context): Map<String, Pair<String, ApplicationInfo?>> {
        val pm = context.packageManager
        val mergedApps = mutableMapOf<String, Pair<String, ApplicationInfo?>>()

        val launcherIntent = Intent(Intent.ACTION_MAIN, null).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val resolveInfos = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.queryIntentActivities(launcherIntent, PackageManager.ResolveInfoFlags.of(0L))
            } else {
                @Suppress("DEPRECATION")
                pm.queryIntentActivities(launcherIntent, 0)
            }
        } catch (_: Throwable) {
            emptyList()
        }
        for (ri in resolveInfos) {
            val pkg = ri.activityInfo?.packageName ?: continue
            if (pkg.isBlank() || mergedApps.containsKey(pkg)) continue
            val label = try {
                ri.loadLabel(pm).toString()
            } catch (_: Throwable) {
                pkg
            }
            mergedApps[pkg] = label to ri.activityInfo?.applicationInfo
        }

        // Secondary fallback for games/dual apps not returned by primary intent query
        try {
            val installed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getInstalledApplications(PackageManager.ApplicationInfoFlags.of(0L))
            } else {
                @Suppress("DEPRECATION")
                pm.getInstalledApplications(0)
            }
            for (info in installed) {
                val pkg = info.packageName ?: continue
                if (pkg.isBlank() || mergedApps.containsKey(pkg)) continue
                if (pm.getLaunchIntentForPackage(pkg) == null) continue
                val label = try {
                    pm.getApplicationLabel(info).toString()
                } catch (_: Throwable) {
                    pkg
                }
                mergedApps[pkg] = label to info
            }
        } catch (_: Throwable) {}

        return mergedApps
    }

    /** Returns every launchable user app + exact today's usage + limit + ReGain configuration. */
    fun getAppsUsageAndLimitsPayload(context: Context): Map<String, Any> {
        val appCtx = context.applicationContext
        ensureCurrentDateLocked(appCtx)
        ensureAutoLimitsSeeded(appCtx, forceReseed = false)

        val hasUsage = isUsageStatsPermissionGranted(appCtx)
        val snapshot = if (hasUsage) {
            ScreenTimeHelper.getTodaySnapshot(appCtx, forceRefresh = true)
        } else {
            flushActiveSession(appCtx)
            null
        }

        val fallbackMap = if (!hasUsage) synchronized(this) { getFallbackUsageMapLocked(appCtx) } else emptyMap()
        val limitsMap = getAllConfiguredLimits(appCtx)
        val pausedLimitsMap = synchronized(this) { getPausedLimitsMapLocked(appCtx) }
        val askOverrides = getAskOverrideMap(appCtx)
        val askDefault = isAskBeforeOpenDefault(appCtx)
        val maxEmergency = getMaxEmergencyUsesPerDay(appCtx)
        val emergencyUsedMap = synchronized(this) { getEmergencyUsedMapLocked(appCtx) }

        val launchable = discoverLaunchableApps(appCtx)
        val appLabels = mutableMapOf<String, String>()
        for ((pkg, pair) in launchable) {
            if (!isProtectedSystemOrUpi(appCtx, pkg)) {
                appLabels[pkg] = pair.first
            }
        }

        val extraPkgs = (snapshot?.packageUsageMs?.keys ?: fallbackMap.keys) + limitsMap.keys
        for (pkg in extraPkgs) {
            if (pkg.isBlank() || isProtectedSystemOrUpi(appCtx, pkg) || appLabels.containsKey(pkg)) continue
            appLabels[pkg] = resolveAppLabel(appCtx, pkg)
        }

        var sumAppSeconds = 0L
        var activeLimitsCount = 0
        var blockedCount = 0

        val rows = appLabels.entries.map { (pkg, name) ->
            val usedMs = if (hasUsage) {
                snapshot?.packageUsageMs?.get(pkg) ?: 0L
            } else {
                fallbackMap[pkg] ?: 0L
            }
            val usedSec = (usedMs / 1000L).toInt()
            val usedMin = (usedMs / 60_000L).toInt()
            val limitMin = limitsMap[pkg] ?: 0
            val savedLimitMin = if (limitMin > 0) limitMin else (pausedLimitsMap[pkg] ?: 0)
            val reached = limitMin > 0 && usedMs >= limitMin * 60_000L
            val emergencyUsed = emergencyUsedMap[pkg] ?: 0
            val emergencyRemaining = (maxEmergency - emergencyUsed).coerceAtLeast(0)
            val category = ScreenTimePreferences.getAppCategory(appCtx, pkg, name)
            val askScope = getAskBeforeOpenScope(appCtx)
            val askBeforeOpen = askOverrides[pkg] ?: (askDefault && matchesAskBeforeOpenScope(appCtx, pkg, name, askScope))

            sumAppSeconds += usedSec
            if (limitMin > 0) activeLimitsCount++
            if (reached) blockedCount++

            mapOf(
                "packageName" to pkg,
                "appName" to name,
                "usedSeconds" to usedSec,
                "usedMinutes" to usedMin,
                "limitMinutes" to limitMin,
                "savedLimitMinutes" to savedLimitMin,
                "isLimitReached" to reached,
                "askBeforeOpen" to askBeforeOpen,
                "emergencyUsesToday" to emergencyUsed,
                "emergencyUsesRemaining" to emergencyRemaining,
                "category" to category,
                "launches" to (snapshot?.appLaunchCounts?.get(pkg) ?: 0)
            )
        }.sortedWith(
            compareByDescending<Map<String, Any>> { (it["isLimitReached"] as? Boolean) == true }
                .thenByDescending { ((it["usedSeconds"] as? Int) ?: 0) > 0 }
                .thenByDescending { (it["usedSeconds"] as? Int) ?: 0 }
                .thenByDescending { ((it["limitMinutes"] as? Int) ?: 0) > 0 }
                .thenBy { (it["appName"] as? String ?: "").lowercase(Locale.ROOT) }
        )

        val totalPhoneSeconds = if (hasUsage && snapshot != null) {
            (snapshot.totalScreenTimeMs / 1000L).toInt()
        } else {
            sumAppSeconds.toInt()
        }
        val avgDailySec = if (hasUsage && snapshot != null) {
            (ScreenTimeHelper.get7DayAverageScreenTimeMs(appCtx, snapshot.totalScreenTimeMs) / 1000L).toInt()
        } else {
            totalPhoneSeconds
        }
        val yesterdaySec = if (hasUsage) {
            (ScreenTimeHelper.getYesterdayScreenTimeMs(appCtx) / 1000L).toInt()
        } else {
            0
        }
        val totalLaunchesToday = snapshot?.appLaunchCounts?.values?.sum() ?: 0
        val appsUsedCount = snapshot?.packageUsageMs?.count { it.value >= 1000L } ?: 0

        val currentPkg = snapshot?.currentPackage ?: ""
        val currentAppName = if (currentPkg.isNotBlank()) resolveAppLabel(appCtx, currentPkg) else ""
        val currentAppSec = if (currentPkg.isNotBlank()) {
            ((snapshot?.packageUsageMs?.get(currentPkg) ?: 0L) / 1000L).toInt()
        } else 0

        val hasOverlay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(appCtx)
        } else true

        val accConnected = FocusShieldAccessibilityService.isServiceConnected
        val accEnabledInSettings =
            accConnected || FocusShieldAccessibilityService.isAccessibilityServiceEnabledInSettings(appCtx)

        return mapOf(
            "hasUsagePermission" to hasUsage,
            "isAccessibilityConnected" to accConnected,
            "isAccessibilityEnabledInSettings" to accEnabledInSettings,
            "hasOverlayPermission" to hasOverlay,
            "isIgnoringBatteryOptimizations" to BatteryOptimizationHelper.isIgnoringBatteryOptimizations(appCtx),
            "totalUsedSeconds" to totalPhoneSeconds,
            "totalPhoneScreenTimeSeconds" to totalPhoneSeconds,
            "yesterdayTotalScreenTimeSeconds" to yesterdaySec,
            "averageDailySeconds" to avgDailySec,
            "totalLaunchesToday" to totalLaunchesToday,
            "appsUsedCount" to appsUsedCount,
            "deviceUnlockCount" to (snapshot?.deviceUnlockCount ?: 0),
            "notificationCount" to (snapshot?.notificationCount ?: 0),
            "currentPackage" to currentPkg,
            "currentAppName" to currentAppName,
            "currentAppUsedSeconds" to currentAppSec,
            "activeLimitsCount" to activeLimitsCount,
            "blockedCount" to blockedCount,
            "autoLimitsEnabled" to isAutoLimitsEnabled(appCtx),
            "askBeforeOpenDefault" to askDefault,
            "askBeforeOpenScope" to getAskBeforeOpenScope(appCtx),
            "topPillMode" to getTopPillMode(appCtx),
            "preLimitRemindersEnabled" to isPreLimitRemindersEnabled(appCtx),
            "maxEmergencyUsesPerDay" to maxEmergency,
            "emergencyDurationMinutes" to getEmergencyDurationMinutes(appCtx),
            "apps" to rows
        )
    }

    fun resolveAppLabel(context: Context, packageName: String): String {
        return try {
            val pm = context.packageManager
            val info = pm.getApplicationInfo(packageName, 0)
            pm.getApplicationLabel(info).toString()
        } catch (_: Throwable) {
            packageName
        }
    }
}
