package com.arete.app.arete

import android.app.KeyguardManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

/**
 * Authoritative, today-only screen time and foreground-usage calculator built strictly
 * on Android UsageEvents from local midnight (00:00:00.000) to now.
 *
 * Avoids UsageStatsManager.queryAndAggregateUsageStats because OS daily buckets often
 * align to UTC or rolling windows and pull yesterday's hours into today.
 */
object ScreenTimeHelper {

    private const val TAG = "ScreenTimeHelper"
    private const val LOOKBACK_BEFORE_MIDNIGHT_MS = 16L * 3600_000L
    private const val CACHE_TTL_MS = 1200L

    private val EXCLUDED_PACKAGES = setOf(
        "com.android.systemui",
        "android",
        "com.google.android.inputmethod.latin",
        "com.android.inputmethod.latin",
        "com.samsung.android.honeyboard",
        "com.touchtype.swiftkey",
        "com.miui.securityinputmethod",
        "com.motorola.launcher3",
        "com.google.android.apps.nexuslauncher",
        "com.android.launcher",
        "com.android.launcher3",
        "com.sec.android.app.launcher",
        "com.miui.home",
        "com.mi.android.globallauncher",
        "com.oppo.launcher",
        "com.coloros.launcher",
        "com.oneplus.launcher",
        "com.vivo.launcher",
        "com.huawei.android.launcher",
        "com.transsion.launcher",
        "com.transsion.hilauncher",
        "com.nothing.launcher",
        "com.bbk.launcher2",
        "com.motorola.mobiledesktop",
        "com.google.android.packageinstaller",
        "com.android.packageinstaller",
        "com.google.android.permissioncontroller",
        "com.android.permissioncontroller",
        "com.google.android.as",
        "com.android.settings.intelligence",
        "com.samsung.android.app.aodservice",
        "com.miui.aod"
    )

    data class TodayUsageSnapshot(
        val totalScreenTimeMs: Long,
        val packageUsageMs: Map<String, Long>,
        val appLaunchCounts: Map<String, Int>,
        val deviceUnlockCount: Int,
        val notificationCount: Int,
        val currentPackage: String,
        val isAwakeUnlocked: Boolean,
        val computedAtMs: Long
    )

    @Volatile
    private var cachedSnapshot: TodayUsageSnapshot? = null

    @Volatile
    private var cachedPastDaysTotalMs: Long = 0L

    @Volatile
    private var cachedYesterdayTotalMs: Long = 0L

    @Volatile
    private var cachedPastDaysCount: Int = 0

    @Volatile
    private var cachedPastDaysComputedAtMs: Long = 0L

    @Volatile
    private var cachedPastDaysDateKey: String = ""

    @Volatile
    private var cachedLaunchers: Set<String> = emptySet()

    @Volatile
    private var launchersCachedAtMs: Long = 0L

    @Volatile
    private var cachedImePackage: String? = null

    @Volatile
    private var imeCachedAtMs: Long = 0L

    // Track non-billable intervals while our ReGain block/prompt overlay covers an app
    private var activeOverlayPkg: String? = null
    private var activeOverlayStartMs: Long = 0L
    private var overlayDateKey: String = ""
    private val blockedOverlayIntervals = mutableMapOf<String, MutableList<Pair<Long, Long>>>()

    private fun todayKey(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    @Synchronized
    fun onOverlayCoverageStarted(packageName: String?) {
        val now = System.currentTimeMillis()
        ensureOverlayDateLocked()
        if (activeOverlayPkg == packageName && activeOverlayStartMs > 0L) return
        onOverlayCoverageEnded()
        if (!packageName.isNullOrBlank()) {
            activeOverlayPkg = packageName
            activeOverlayStartMs = now
        }
    }

    @Synchronized
    fun onOverlayCoverageEnded() {
        val now = System.currentTimeMillis()
        ensureOverlayDateLocked()
        val pkg = activeOverlayPkg
        val start = activeOverlayStartMs
        activeOverlayPkg = null
        activeOverlayStartMs = 0L
        if (!pkg.isNullOrBlank() && start > 0L && now > start) {
            blockedOverlayIntervals.getOrPut(pkg) { mutableListOf() }.add(start to now)
            invalidateCache()
        }
    }

    @Synchronized
    private fun ensureOverlayDateLocked() {
        val today = todayKey()
        if (overlayDateKey != today) {
            overlayDateKey = today
            blockedOverlayIntervals.clear()
            activeOverlayPkg = null
            activeOverlayStartMs = 0L
        }
    }

    @Synchronized
    private fun getBlockedIntervalsSnapshot(
        packageName: String,
        midnightMs: Long,
        nowMs: Long
    ): List<Pair<Long, Long>> {
        ensureOverlayDateLocked()
        val list = blockedOverlayIntervals[packageName]?.toMutableList() ?: mutableListOf()
        if (activeOverlayPkg == packageName && activeOverlayStartMs > 0L && nowMs > activeOverlayStartMs) {
            list.add(activeOverlayStartMs to nowMs)
        }
        return list.mapNotNull { (s, e) ->
            val cs = max(s, midnightMs)
            val ce = min(e, nowMs)
            if (ce > cs) cs to ce else null
        }
    }

    fun invalidateCache() {
        cachedSnapshot = null
    }

    fun midnightStartMs(): Long {
        return Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    fun isDeviceAwakeAndUnlocked(context: Context): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val km = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val interactive = pm?.isInteractive ?: true
        val locked = km?.isKeyguardLocked ?: false
        return interactive && !locked
    }

    fun getTodaySnapshot(context: Context, forceRefresh: Boolean = false): TodayUsageSnapshot {
        val now = System.currentTimeMillis()
        val existing = cachedSnapshot
        if (!forceRefresh && existing != null && (now - existing.computedAtMs) < CACHE_TTL_MS) {
            return existing
        }

        val startTime = midnightStartMs()
        val lookbackStart = startTime - LOOKBACK_BEFORE_MIDNIGHT_MS
        val awakeUnlocked = isDeviceAwakeAndUnlocked(context)
        val usageStatsManager = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
        if (usageStatsManager == null) {
            return TodayUsageSnapshot(
                totalScreenTimeMs = 0L,
                packageUsageMs = emptyMap(),
                appLaunchCounts = emptyMap(),
                deviceUnlockCount = 0,
                notificationCount = 0,
                currentPackage = "",
                isAwakeUnlocked = awakeUnlocked,
                computedAtMs = now
            )
        }

        val rawIntervals = mutableMapOf<String, MutableList<Pair<Long, Long>>>()
        val appLaunchCounts = mutableMapOf<String, Int>()
        var deviceUnlockCount = 0
        var notificationCount = 0

        var activePkg: String? = null
        var activeStartMs = 0L
        val activeComponents = mutableSetOf<String>()
        var lastResumedPackage = ""
        var screenInteractive = true

        fun closeActive(endMs: Long) {
            val pkg = activePkg
            if (pkg != null && endMs > activeStartMs) {
                val clampedStart = max(activeStartMs, startTime)
                val clampedEnd = min(endMs, now)
                if (clampedEnd > clampedStart && !isExcluded(context, pkg)) {
                    rawIntervals.getOrPut(pkg) { mutableListOf() }.add(clampedStart to clampedEnd)
                }
            }
            activePkg = null
            activeStartMs = 0L
            activeComponents.clear()
        }

        try {
            val events = usageStatsManager.queryEvents(lookbackStart, now)
            val event = UsageEvents.Event()

            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                val ts = event.timeStamp
                val pkg = event.packageName?.toString()
                val cls = event.className?.toString() ?: ""

                when (event.eventType) {
                    UsageEvents.Event.KEYGUARD_HIDDEN -> {
                        if (ts >= startTime) {
                            deviceUnlockCount++
                        }
                        screenInteractive = true
                    }
                    UsageEvents.Event.SCREEN_INTERACTIVE -> {
                        screenInteractive = true
                    }
                    UsageEvents.Event.SCREEN_NON_INTERACTIVE,
                    UsageEvents.Event.KEYGUARD_SHOWN,
                    UsageEvents.Event.DEVICE_SHUTDOWN,
                    UsageEvents.Event.DEVICE_STARTUP -> {
                        closeActive(ts)
                        screenInteractive = false
                        lastResumedPackage = ""
                    }
                    12 /* NOTIFICATION_INTERRUPTION */ -> {
                        if (ts >= startTime && pkg != null && !isExcluded(context, pkg)) {
                            notificationCount++
                        }
                    }
                    UsageEvents.Event.ACTIVITY_RESUMED -> {
                        if (pkg != null) {
                            val isInterruptionUi = pkg == context.packageName &&
                                cls.endsWith("FocusShieldInterruptionActivity")
                            if (isExcluded(context, pkg) || isInterruptionUi) {
                                closeActive(ts)
                                lastResumedPackage = ""
                            } else {
                                if (activePkg != null && activePkg != pkg) {
                                    closeActive(ts)
                                }
                                if (activePkg == null) {
                                    activePkg = pkg
                                    activeStartMs = ts
                                    activeComponents.clear()
                                    if (ts >= startTime) {
                                        appLaunchCounts[pkg] = (appLaunchCounts[pkg] ?: 0) + 1
                                    }
                                }
                                val compKey = "$pkg|$cls"
                                activeComponents.add(compKey)
                                lastResumedPackage = pkg
                                screenInteractive = true
                            }
                        }
                    }
                    UsageEvents.Event.ACTIVITY_PAUSED -> {
                        if (pkg != null && pkg == activePkg) {
                            val compKey = "$pkg|$cls"
                            if (!activeComponents.remove(compKey) && cls.isBlank()) {
                                activeComponents.clear()
                            }
                            if (activeComponents.isEmpty()) {
                                closeActive(ts)
                                if (lastResumedPackage == pkg) {
                                    lastResumedPackage = ""
                                }
                            }
                        }
                    }
                    UsageEvents.Event.ACTIVITY_STOPPED,
                    24 /* ACTIVITY_DESTROYED */ -> {
                        if (pkg != null && pkg == activePkg) {
                            val compKey = "$pkg|$cls"
                            if (activeComponents.remove(compKey) && activeComponents.isEmpty()) {
                                closeActive(ts)
                                if (lastResumedPackage == pkg) {
                                    lastResumedPackage = ""
                                }
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error parsing usage events: ${e.message}")
        }

        // Only credit the still-open tail interval up to `now` when the screen is awake & unlocked.
        if (activePkg != null && screenInteractive && awakeUnlocked) {
            closeActive(now)
        } else {
            activePkg = null
            activeStartMs = 0L
            activeComponents.clear()
            if (!awakeUnlocked) {
                lastResumedPackage = ""
            }
        }

        // Subtract any intervals when our ReGain prompt/block overlay covered the app
        val adjustedIntervalsByPkg = mutableMapOf<String, List<Pair<Long, Long>>>()
        val allCountedIntervals = mutableListOf<Pair<Long, Long>>()
        val packageUsageMs = mutableMapOf<String, Long>()

        for ((pkg, intervals) in rawIntervals) {
            val merged = mergeIntervals(intervals)
            val blocked = getBlockedIntervalsSnapshot(pkg, startTime, now)
            val effective = if (blocked.isEmpty()) merged else subtractIntervals(merged, blocked)
            val totalPkgMs = effective.sumOf { (s, e) -> (e - s).coerceAtLeast(0L) }
            if (totalPkgMs > 0L) {
                packageUsageMs[pkg] = totalPkgMs
                adjustedIntervalsByPkg[pkg] = effective
                allCountedIntervals.addAll(effective)
            }
        }

        val totalScreenTimeMs = mergeIntervals(allCountedIntervals)
            .sumOf { (s, e) -> (e - s).coerceAtLeast(0L) }

        val currentPkg = if (awakeUnlocked) lastResumedPackage else ""

        val snapshot = TodayUsageSnapshot(
            totalScreenTimeMs = totalScreenTimeMs,
            packageUsageMs = packageUsageMs,
            appLaunchCounts = appLaunchCounts,
            deviceUnlockCount = deviceUnlockCount,
            notificationCount = notificationCount,
            currentPackage = currentPkg,
            isAwakeUnlocked = awakeUnlocked,
            computedAtMs = now
        )
        cachedSnapshot = snapshot
        return snapshot
    }

    fun getPackageUsedMsToday(
        context: Context,
        packageName: String,
        forceRefresh: Boolean = false
    ): Long {
        if (packageName.isBlank() || isExcluded(context, packageName)) return 0L
        return getTodaySnapshot(context, forceRefresh).packageUsageMs[packageName] ?: 0L
    }

    fun getTodayUsageStats(context: Context, forceRefresh: Boolean = false): Map<String, Any> {
        val snapshot = getTodaySnapshot(context, forceRefresh)
        val pm = context.packageManager

        val appMinutesMap = mutableMapOf<String, Int>()
        val appSecondsMap = mutableMapOf<String, Int>()
        val appDetailsList = mutableListOf<Map<String, Any>>()

        var productiveTimeMs = 0L
        var distractionTimeMs = 0L
        var neutralTimeMs = 0L

        for ((pkg, ms) in snapshot.packageUsageMs) {
            val secs = (ms / 1000L).toInt()
            val mins = (ms / 60_000L).toInt()
            appSecondsMap[pkg] = secs
            appMinutesMap[pkg] = mins

            val appLabel = try {
                val appInfo = pm.getApplicationInfo(pkg, 0)
                pm.getApplicationLabel(appInfo).toString()
            } catch (_: Exception) {
                pkg
            }

            val category = ScreenTimePreferences.getAppCategory(context, pkg, appLabel)
            when (category) {
                "productive" -> productiveTimeMs += ms
                "distraction" -> distractionTimeMs += ms
                else -> neutralTimeMs += ms
            }

            appDetailsList.add(
                mapOf(
                    "packageName" to pkg,
                    "appName" to appLabel,
                    "minutes" to mins,
                    "seconds" to secs,
                    "category" to category,
                    "launches" to (snapshot.appLaunchCounts[pkg] ?: 0)
                )
            )
        }

        appDetailsList.sortByDescending { (it["seconds"] as? Int) ?: 0 }

        val totalMinutes = (snapshot.totalScreenTimeMs / 60_000L).toInt()
        val totalSeconds = (snapshot.totalScreenTimeMs / 1000L).toInt()
        val productiveMinutes = (productiveTimeMs / 60_000L).toInt()
        val distractionMinutes = (distractionTimeMs / 60_000L).toInt()
        val neutralMinutes = (neutralTimeMs / 60_000L).toInt()

        val currentPkg = snapshot.currentPackage
        val currentAppMinutes = appMinutesMap[currentPkg] ?: 0
        val currentAppSeconds = appSecondsMap[currentPkg] ?: 0
        val currentAppName = try {
            if (currentPkg.isNotBlank()) {
                val info = pm.getApplicationInfo(currentPkg, 0)
                pm.getApplicationLabel(info).toString()
            } else ""
        } catch (_: Exception) {
            currentPkg
        }

        val category = ScreenTimePreferences.getAppCategory(context, currentPkg, currentAppName)
        val avgDailyMs = get7DayAverageScreenTimeMs(context, snapshot.totalScreenTimeMs)
        val yesterdayMs = getYesterdayScreenTimeMs(context)
        val totalLaunchesToday = snapshot.appLaunchCounts.values.sum()
        val appsUsedCount = snapshot.packageUsageMs.count { it.value >= 1000L }

        return mapOf(
            "totalScreenTimeMinutes" to totalMinutes,
            "totalScreenTimeSeconds" to totalSeconds,
            "yesterdayScreenTimeMinutes" to (yesterdayMs / 60_000L).toInt(),
            "yesterdayScreenTimeSeconds" to (yesterdayMs / 1000L).toInt(),
            "averageDailyMinutes" to (avgDailyMs / 60_000L).toInt(),
            "averageDailySeconds" to (avgDailyMs / 1000L).toInt(),
            "totalLaunchesToday" to totalLaunchesToday,
            "appsUsedCount" to appsUsedCount,
            "currentPackage" to currentPkg,
            "currentAppName" to currentAppName,
            "currentAppMinutes" to currentAppMinutes,
            "currentAppSeconds" to currentAppSeconds,
            "category" to category,
            "appUsageMinutes" to appMinutesMap,
            "appUsageSeconds" to appSecondsMap,
            "deviceUnlockCount" to snapshot.deviceUnlockCount,
            "notificationCount" to snapshot.notificationCount,
            "productiveMinutes" to productiveMinutes,
            "distractionMinutes" to distractionMinutes,
            "neutralMinutes" to neutralMinutes,
            "appDetails" to appDetailsList,
            "shortFormBlockedCount" to 0,
            "isShortFormBlockingEnabled" to false,
            "remainingQuickPassSeconds" to 0
        )
    }

    private fun mergeIntervals(intervals: List<Pair<Long, Long>>): List<Pair<Long, Long>> {
        if (intervals.isEmpty()) return emptyList()
        val sorted = intervals.sortedBy { it.first }
        val result = ArrayList<Pair<Long, Long>>(sorted.size)
        var curStart = sorted[0].first
        var curEnd = sorted[0].second
        for (i in 1 until sorted.size) {
            val (s, e) = sorted[i]
            if (s <= curEnd) {
                if (e > curEnd) curEnd = e
            } else {
                result.add(curStart to curEnd)
                curStart = s
                curEnd = e
            }
        }
        result.add(curStart to curEnd)
        return result
    }

    private fun subtractIntervals(
        sources: List<Pair<Long, Long>>,
        blockedRaw: List<Pair<Long, Long>>
    ): List<Pair<Long, Long>> {
        val blocked = mergeIntervals(blockedRaw)
        if (blocked.isEmpty()) return sources
        val out = ArrayList<Pair<Long, Long>>(sources.size)
        for ((s0, e0) in sources) {
            var curStart = s0
            for ((bs, be) in blocked) {
                if (be <= curStart) continue
                if (bs >= e0) break
                if (bs > curStart) {
                    out.add(curStart to min(bs, e0))
                }
                if (be >= e0) {
                    curStart = e0
                    break
                }
                curStart = be
            }
            if (curStart < e0) {
                out.add(curStart to e0)
            }
        }
        return out
    }

    fun isExcluded(context: Context, pkg: String?): Boolean {
        if (pkg.isNullOrBlank()) return true
        if (EXCLUDED_PACKAGES.contains(pkg)) return true
        if (pkg.startsWith("com.android.internal")) return true
        if (isDefaultImePackage(context, pkg)) return true
        return isHomeLauncher(context, pkg)
    }

    private fun isDefaultImePackage(context: Context, pkg: String): Boolean {
        val now = System.currentTimeMillis()
        if (now - imeCachedAtMs > 60_000L) {
            imeCachedAtMs = now
            cachedImePackage = try {
                val ime = Settings.Secure.getString(
                    context.contentResolver,
                    Settings.Secure.DEFAULT_INPUT_METHOD
                )
                ime?.substringBefore('/')?.takeIf { it.isNotBlank() }
            } catch (_: Throwable) {
                null
            }
        }
        return cachedImePackage == pkg
    }

    fun isHomeLauncher(context: Context, pkg: String): Boolean {
        val now = System.currentTimeMillis()
        if (cachedLaunchers.isEmpty() || (now - launchersCachedAtMs) > 60_000L) {
            launchersCachedAtMs = now
            val set = mutableSetOf<String>()
            try {
                val intent = Intent(Intent.ACTION_MAIN).apply { addCategory(Intent.CATEGORY_HOME) }
                val pm = context.packageManager
                val infos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0L))
                } else {
                    @Suppress("DEPRECATION")
                    pm.queryIntentActivities(intent, 0)
                }
                for (ri in infos) {
                    ri.activityInfo?.packageName?.let { set.add(it) }
                }
            } catch (_: Throwable) {}
            cachedLaunchers = set
        }
        return cachedLaunchers.contains(pkg)
    }

    /**
     * Computes genuine 7-day rolling daily average and previous local calendar day screen time
     * from UsageEvents (cached 5m to keep IO ultra-lightweight).
     */
    private fun ensurePastDaysComputed(context: Context) {
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
            ?: return
        val now = System.currentTimeMillis()
        val todayStart = midnightStartMs()
        val yesterdayStart = todayStart - 24L * 3600_000L
        val dateKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(todayStart))

        if (cachedPastDaysDateKey == dateKey && (now - cachedPastDaysComputedAtMs) <= 5L * 60_000L) {
            return
        }

        val sixDaysAgo = todayStart - 6L * 24L * 3600_000L
        var pastTotalMs = 0L
        var yesterdayTotalMs = 0L
        val activeDayStarts = mutableSetOf<Long>()
        var activePkg: String? = null
        var activeStartMs = 0L
        var screenInteractive = true

        fun closePastInterval(endMs: Long) {
            val pkg = activePkg
            if (pkg != null && endMs > activeStartMs && !isExcluded(context, pkg)) {
                val s = max(activeStartMs, sixDaysAgo)
                val e = min(endMs, todayStart)
                if (e > s) {
                    val dur = (e - s).coerceAtMost(12L * 3600_000L)
                    pastTotalMs += dur
                    if (e > yesterdayStart) {
                        val ys = max(s, yesterdayStart)
                        val yDur = (e - ys).coerceAtMost(12L * 3600_000L)
                        yesterdayTotalMs += max(0L, yDur)
                    }
                    val dayIndex = ((s - sixDaysAgo) / (24L * 3600_000L))
                    activeDayStarts.add(dayIndex)
                }
            }
            activePkg = null
            activeStartMs = 0L
        }

        try {
            val events = usm.queryEvents(sixDaysAgo, todayStart)
            val ev = UsageEvents.Event()
            while (events.hasNextEvent()) {
                events.getNextEvent(ev)
                val ts = ev.timeStamp
                val pkg = ev.packageName?.toString()
                when (ev.eventType) {
                    UsageEvents.Event.SCREEN_NON_INTERACTIVE,
                    UsageEvents.Event.KEYGUARD_SHOWN,
                    UsageEvents.Event.DEVICE_SHUTDOWN,
                    UsageEvents.Event.DEVICE_STARTUP -> {
                        closePastInterval(ts)
                        screenInteractive = false
                    }
                    UsageEvents.Event.KEYGUARD_HIDDEN,
                    UsageEvents.Event.SCREEN_INTERACTIVE -> {
                        screenInteractive = true
                    }
                    UsageEvents.Event.ACTIVITY_RESUMED -> {
                        if (pkg != null) {
                            closePastInterval(ts)
                            if (!isExcluded(context, pkg) && screenInteractive) {
                                activePkg = pkg
                                activeStartMs = ts
                            }
                        }
                    }
                    UsageEvents.Event.ACTIVITY_PAUSED,
                    UsageEvents.Event.ACTIVITY_STOPPED -> {
                        if (pkg != null && pkg == activePkg) {
                            closePastInterval(ts)
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Unable to compute 7-day average screen time: ${e.message}")
        }
        closePastInterval(todayStart)

        cachedPastDaysTotalMs = pastTotalMs
        cachedYesterdayTotalMs = yesterdayTotalMs
        cachedPastDaysCount = activeDayStarts.size
        cachedPastDaysDateKey = dateKey
        cachedPastDaysComputedAtMs = now
    }

    fun getYesterdayScreenTimeMs(context: Context): Long {
        ensurePastDaysComputed(context)
        return cachedYesterdayTotalMs
    }

    fun get7DayAverageScreenTimeMs(context: Context, todayScreenTimeMs: Long): Long {
        ensurePastDaysComputed(context)
        val totalDays = (cachedPastDaysCount + 1).coerceAtLeast(1)
        return (cachedPastDaysTotalMs + todayScreenTimeMs) / totalDays
    }
}
