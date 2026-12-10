package com.arete.app.arete

import android.accessibilityservice.AccessibilityService
import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.text.TextUtils
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.LinkedHashMap
import java.util.Locale
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/**
 * Ultra-fast, zero-IPC-backlog Instagram Reel Counter, Watch-Time Tracker &
 * Progressive Brain Condition Floating Overlay.
 *
 * Key performance architecture:
 * - NEVER queries `rootInActiveWindow` on every intermediate `TYPE_VIEW_SCROLLED` frame.
 *   During a swipe, Android emits 20-30 scroll events; reading `fromIndex`/`toIndex`/`scrollDeltaY`
 *   takes <0.02ms in memory without touching Binder IPC.
 * - Queries `rootInActiveWindow` ONLY once after a swipe settles (240ms) or on discrete
 *   tab selection/window state transitions.
 * - Uses BrainPal's fast native C++ `findAccessibilityNodeInfosByViewId` first (<8ms)
 *   before falling back to a bounded tree check.
 */
object InstagramReelTracker {
    private const val TAG = "InstagramReelTracker"
    private const val PREFS_NAME = "arete_instagram_reel_prefs"

    private const val KEY_DAILY_COUNTS = "daily_counts_v2"
    private const val KEY_DAILY_WATCH_SECONDS = "daily_watch_seconds_v2"
    private const val KEY_TOTAL_COUNT = "lifetime_count_v2"
    private const val KEY_TOTAL_WATCH_SECONDS = "lifetime_watch_seconds_v2"
    private const val KEY_SESSION_ACTIVE = "session_active_v2"
    private const val KEY_SESSION_COUNT = "session_count_v2"
    private const val KEY_SESSION_WATCH_SECONDS = "session_watch_seconds_v2"
    private const val KEY_SESSION_STARTED_AT = "session_started_at_v2"
    private const val KEY_LAST_COUNT_AT = "last_count_at_v2"
    private const val KEY_OVERLAY_X = "overlay_pos_x_v1"
    private const val KEY_OVERLAY_Y = "overlay_pos_y_v1"
    private const val KEY_REELS_LIMIT_ENABLED = "reels_limit_enabled_v1"
    private const val KEY_DAILY_REELS_LIMIT = "daily_reels_limit_v1"
    private const val KEY_LAST_ACTIVE_DATE = "last_active_date_v1"
    private const val KEY_DEDUP_ENTRIES_V1 = "counted_reel_entries_v1"
    private const val KEY_DEDUP_DATE_V1 = "counted_reel_date_v1"

    const val DEFAULT_DAILY_REELS_LIMIT = 30
    const val MIN_DAILY_REELS_LIMIT = 1
    const val MAX_DAILY_REELS_LIMIT = 500
    private const val REELS_BLOCK_BACK_GRACE_MS = 450L

    // Responsive, deduplicated timing constants
    private const val INITIAL_REEL_DWELL_MS = 380L
    private const val FEED_REEL_DWELL_MS = 450L
    private const val SCROLL_SETTLE_MS = 260L
    private const val SCROLL_SETTLE_DWELL_MS = 300L
    private const val MIN_COUNT_INTERVAL_MS = 850L
    private const val SCROLL_ACCUMULATION_DECAY_MS = 650L
    private const val MIN_SINGLE_SCROLL_DELTA_PX = 18
    private const val REELS_EXIT_GRACE_MS = 2_800L
    private const val INACTIVE_SCROLL_PROBE_THROTTLE_MS = 340L
    private const val INACTIVE_CONTENT_PROBE_THROTTLE_MS = 420L
    private const val ACTIVE_CONTENT_PROBE_THROTTLE_MS = 900L
    private const val ACTIVE_FEED_CONTENT_PROBE_THROTTLE_MS = 550L
    private const val WATCH_TICK_INTERVAL_MS = 1_000L
    private const val MAX_IDLE_WATCH_MS = 90_000L
    private const val MIN_SCROLL_DISTANCE_PX = 360
    private const val MAX_TREE_NODES = 480
    private const val MAX_TREE_DEPTH = 20

    // Synchronized Brain Condition thresholds (matches UI categories)
    private const val THRESHOLD_FRESH_MAX = 30
    private const val THRESHOLD_SLIGHTLY_TIRED_MAX = 60
    private const val THRESHOLD_WILTED_MAX = 100

    private val handler = Handler(Looper.getMainLooper())
    @Volatile private var appContext: Context? = null
    @Volatile private var serviceContext: Context? = null

    private var reelsScreenActive = false
    private var currentModeFullScreen = true
    private var commentsOverlayOpen = false
    private var lastInteractionRealtimeMs = 0L
    private var lastInactiveScrollProbeAt = 0L
    private var lastInactiveContentProbeAt = 0L
    private var lastActiveContentProbeAt = 0L
    private var lastWatchVerifyTickCount = 0

    // Normalized Reel identity & daily deduplication state
    private val dedupState = ReelDeduplicationEngine.DailyReelTrackerState(maxEntries = 500)
    private var dedupLoadedDate: String? = null
    private var lastObservedIdentity: ReelDeduplicationEngine.ReelIdentity? = null
    private var lastObservedSignature: String? = null
    private var lastCountedSignature: String? = null
    private var lastPageIndex = -1
    private var lastCountedPageIndex = -1
    private var accumulatedScrollY = 0
    private var lastScrollDeltaElapsedMs = 0L
    private var confirmedVerticalTransitionSinceCount = false
    private var scrollGestureScheduled = false
    private var initialReelCountedInSession = false
    private var lastCountElapsedMs = 0L
    private var pendingCandidateGeneration = 0L

    // Watch-time tracking state
    private var lastWatchTickRealtimeMs = 0L
    private var unpersistedWatchSeconds = 0

    // Runnables & Overlay views
    private var delayedEntryProbe1: Runnable? = null
    private var delayedEntryProbe2: Runnable? = null
    private var delayedEntryProbe3: Runnable? = null
    private var delayedEntryProbe4: Runnable? = null
    private var inactiveScrollSettleRunnable: Runnable? = null
    private var candidateCountRunnable: Runnable? = null
    private var scrollSettleRunnable: Runnable? = null
    private var reelsExitRunnable: Runnable? = null
    private var windowManager: WindowManager? = null
    private var overlayContainer: LinearLayout? = null
    private var brainAvatarView: BrainConditionAvatarView? = null
    private var titleTextView: TextView? = null
    private var subtitleTextView: TextView? = null
    private var rotFillView: View? = null
    private var lastDisplayedCount = -1
    private var overlayAttachPendingUntilElapsed = 0L
    private var isOverlayDragging = false

    @Volatile private var limitReachedGraceSignature: String? = null
    @Volatile private var limitReachedGraceIdentity: ReelDeduplicationEngine.ReelIdentity? = null
    @Volatile private var reelsBlockBackGraceUntilElapsed = 0L
    private var blockedOverlayWindowManager: WindowManager? = null
    private var reelsBlockedOverlayView: FrameLayout? = null
    private var reelsBlockedOverlayCountView: TextView? = null
    private var reelsBlockedOverlaySubtitleView: TextView? = null
    private var postBackVerifyRunnable: Runnable? = null

    private val watchTimeTicker = object : Runnable {
        override fun run() {
            val ctx = appContext
            if (!reelsScreenActive || ctx == null) return
            val now = SystemClock.elapsedRealtime()
            if (lastWatchTickRealtimeMs > 0L) {
                val idleMs = now - lastInteractionRealtimeMs
                if (idleMs <= MAX_IDLE_WATCH_MS) {
                    val deltaSec = ((now - lastWatchTickRealtimeMs) / 1000L).toInt().coerceIn(0, 5)
                    if (deltaSec > 0) {
                        unpersistedWatchSeconds += deltaSec
                        lastWatchTickRealtimeMs = now
                        if (unpersistedWatchSeconds >= 2) {
                            flushWatchTime(ctx)
                        }
                        val todayCount = getTodayCount(ctx)
                        val todayWatch = getTodayWatchSeconds(ctx) + unpersistedWatchSeconds
                        updateOverlayTexts(todayCount, todayWatch, animatePulse = false)
                    }
                } else {
                    lastWatchTickRealtimeMs = now
                }
            } else {
                lastWatchTickRealtimeMs = now
            }

            // Every 2 seconds, verify Reels/Feed Reel is still visible and overlay is healthy
            lastWatchVerifyTickCount++
            if (lastWatchVerifyTickCount % 2 == 0) {
                verifyReelsStillForeground(ctx, now)
            }

            handler.postDelayed(this, WATCH_TICK_INTERVAL_MS)
        }
    }

    private data class ReelWindowScan(
        val isReelsViewer: Boolean,
        val isFullScreenViewer: Boolean,
        val isStoryViewer: Boolean,
        val isCommentsOpen: Boolean,
        val signature: String?,
        val identity: ReelDeduplicationEngine.ReelIdentity? = null
    )

    fun onInstagramEvent(
        context: Context,
        event: AccessibilityEvent,
        rootProvider: () -> AccessibilityNodeInfo?
    ) {
        if (context is AccessibilityService) {
            serviceContext = context
        }
        val appCtx = context.applicationContext
        appContext = appCtx
        val now = SystemClock.elapsedRealtime()
        lastInteractionRealtimeMs = now
        val eventType = event.eventType

        // FAST PATH 1: Already inside Reels and user is scrolling -> process in memory (<0.02ms),
        // without hammering rootInActiveWindow during fling frames.
        if (eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED) {
            if (reelsScreenActive) {
                if (!commentsOverlayOpen) {
                    handleScroll(appCtx, event)
                }
                return
            }
            // Also schedule ONE settled post-scroll check when scrolling Home/Search/Profile feeds
            // so whichever inline Feed Reel stops on screen gets detected cleanly.
            scheduleInactiveScrollSettle(appCtx)
            if (now - lastInactiveScrollProbeAt < INACTIVE_SCROLL_PROBE_THROTTLE_MS) {
                return
            }
            lastInactiveScrollProbeAt = now
        }

        // FAST PATH 2: Heavily throttle TYPE_WINDOW_CONTENT_CHANGED before touching Binder IPC.
        // Enables zero-lag detection right after Instagram account switches or lazy Feed/Reel loads.
        if (eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {
            if (reelsScreenActive) {
                val interval = if (lastObservedSignature.isNullOrBlank() || !currentModeFullScreen) {
                    ACTIVE_FEED_CONTENT_PROBE_THROTTLE_MS
                } else {
                    ACTIVE_CONTENT_PROBE_THROTTLE_MS
                }
                if (now - lastActiveContentProbeAt < interval) return
                lastActiveContentProbeAt = now
            } else {
                if (now - lastInactiveContentProbeAt < INACTIVE_CONTENT_PROBE_THROTTLE_MS) return
                lastInactiveContentProbeAt = now
            }
        }

        var root: AccessibilityNodeInfo? = null
        val scan = try {
            root = rootProvider()
            if (root == null) {
                if (eventType != AccessibilityEvent.TYPE_VIEW_SCROLLED &&
                    eventType != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
                ) {
                    scheduleDelayedEntryProbes(appCtx)
                }
                return
            }
            scanInstagramWindow(root, now, fromScrollSettle = false)
        } finally {
            try { root?.recycle() } catch (_: Throwable) {}
        }

        applyWindowScanResult(appCtx, scan, eventType, now, fromScrollSettle = false, scrollEvent = event)
    }

    private fun applyWindowScanResult(
        appCtx: Context,
        scan: ReelWindowScan,
        eventType: Int,
        now: Long,
        fromScrollSettle: Boolean,
        scrollEvent: AccessibilityEvent? = null
    ) {
        if (scan.isStoryViewer) {
            cancelDelayedEntryProbes()
            leaveReelsScreen(appCtx)
            return
        }

        commentsOverlayOpen = scan.isCommentsOpen
        if (!scan.isReelsViewer) {
            limitReachedGraceSignature = null
            if (reelsScreenActive) {
                scheduleReelsExit(appCtx)
            }
            if (eventType == AccessibilityEvent.TYPE_VIEW_CLICKED ||
                eventType == AccessibilityEvent.TYPE_VIEW_SELECTED ||
                eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
            ) {
                // Account switching, deep-linking, or opening a feed/search/DM Reel often loads async 200-2400ms later
                scheduleDelayedEntryProbes(appCtx)
            }
            return
        }

        cancelDelayedEntryProbes()
        cancelInactiveScrollSettle()
        cancelPendingReelsExit()
        currentModeFullScreen = scan.isFullScreenViewer
        if (handleHardBlockIfNeeded(appCtx, scan)) {
            return
        }

        val scanIdentity = scan.identity
        if (scanIdentity != null) {
            lastObservedIdentity = scanIdentity
            lastObservedSignature = scanIdentity.signatureKey
        } else if (!scan.signature.isNullOrBlank()) {
            lastObservedSignature = scan.signature
        }

        if (!reelsScreenActive) {
            activateReelsSession(appCtx, scan.isFullScreenViewer, initialScan = scan)
            if (eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED && scrollEvent != null && !commentsOverlayOpen) {
                handleScroll(appCtx, scrollEvent)
            }
        } else {
            ensureOverlayHealthy(appCtx)
            if (!commentsOverlayOpen && (fromScrollSettle || scanIdentity != null)) {
                val delay = when {
                    fromScrollSettle -> if (scan.isFullScreenViewer) SCROLL_SETTLE_DWELL_MS else FEED_REEL_DWELL_MS
                    scan.isFullScreenViewer -> 220L
                    else -> FEED_REEL_DWELL_MS
                }
                evaluateAndScheduleIfUnseen(
                    context = appCtx,
                    scan = scan,
                    delayMs = delay,
                    isInitialEntry = !initialReelCountedInSession
                )
            }
        }
    }

    private fun scheduleInactiveScrollSettle(appCtx: Context) {
        inactiveScrollSettleRunnable?.let(handler::removeCallbacks)
        val runnable = Runnable {
            inactiveScrollSettleRunnable = null
            if (!reelsScreenActive) {
                probeActiveWindowNow(appCtx, bypassActiveCheck = false)
            }
        }
        inactiveScrollSettleRunnable = runnable
        handler.postDelayed(runnable, 300L)
    }

    private fun cancelInactiveScrollSettle() {
        inactiveScrollSettleRunnable?.let(handler::removeCallbacks)
        inactiveScrollSettleRunnable = null
    }

    private fun scheduleDelayedEntryProbes(appCtx: Context) {
        cancelDelayedEntryProbes()
        val p1 = Runnable {
            delayedEntryProbe1 = null
            probeActiveWindowNow(appCtx, bypassActiveCheck = true)
        }
        val p2 = Runnable {
            delayedEntryProbe2 = null
            probeActiveWindowNow(appCtx, bypassActiveCheck = true)
        }
        val p3 = Runnable {
            delayedEntryProbe3 = null
            probeActiveWindowNow(appCtx, bypassActiveCheck = true)
        }
        val p4 = Runnable {
            delayedEntryProbe4 = null
            probeActiveWindowNow(appCtx, bypassActiveCheck = true)
        }
        delayedEntryProbe1 = p1
        delayedEntryProbe2 = p2
        delayedEntryProbe3 = p3
        delayedEntryProbe4 = p4
        handler.postDelayed(p1, 220L)
        handler.postDelayed(p2, 620L)
        handler.postDelayed(p3, 1_350L)
        handler.postDelayed(p4, 2_300L)
    }

    private fun cancelDelayedEntryProbes() {
        delayedEntryProbe1?.let(handler::removeCallbacks); delayedEntryProbe1 = null
        delayedEntryProbe2?.let(handler::removeCallbacks); delayedEntryProbe2 = null
        delayedEntryProbe3?.let(handler::removeCallbacks); delayedEntryProbe3 = null
        delayedEntryProbe4?.let(handler::removeCallbacks); delayedEntryProbe4 = null
    }

    private fun probeActiveWindowNow(appCtx: Context, bypassActiveCheck: Boolean) {
        if (!bypassActiveCheck && reelsScreenActive) return
        val service = FocusShieldAccessibilityService.instance ?: return
        var root: AccessibilityNodeInfo? = null
        try {
            root = service.rootInActiveWindow ?: return
            if (root.packageName?.toString() != "com.instagram.android") return
            val now = SystemClock.elapsedRealtime()
            val scan = scanInstagramWindow(root, now, fromScrollSettle = false)
            if (scan.isStoryViewer) {
                limitReachedGraceSignature = null
                dismissReelsBlockedOverlay()
                leaveReelsScreen(appCtx)
                return
            }
            commentsOverlayOpen = scan.isCommentsOpen
            if (scan.isReelsViewer) {
                currentModeFullScreen = scan.isFullScreenViewer
                if (handleHardBlockIfNeeded(appCtx, scan)) {
                    return
                }
                val scanId = scan.identity
                if (scanId != null) {
                    lastObservedIdentity = scanId
                    lastObservedSignature = scanId.signatureKey
                } else if (!scan.signature.isNullOrBlank()) {
                    lastObservedSignature = scan.signature
                }
                cancelPendingReelsExit()
                if (!reelsScreenActive) {
                    activateReelsSession(appCtx, scan.isFullScreenViewer, initialScan = scan)
                } else {
                    ensureOverlayHealthy(appCtx)
                    if (!commentsOverlayOpen && scanId != null) {
                        evaluateAndScheduleIfUnseen(
                            context = appCtx,
                            scan = scan,
                            delayMs = if (scan.isFullScreenViewer) 220L else FEED_REEL_DWELL_MS,
                            isInitialEntry = !initialReelCountedInSession
                        )
                    }
                }
            } else {
                limitReachedGraceSignature = null
                if (reelsBlockedOverlayView != null) {
                    dismissReelsBlockedOverlay()
                }
            }
        } catch (_: Throwable) {
        } finally {
            try { root?.recycle() } catch (_: Throwable) {}
        }
    }

    private fun verifyReelsStillForeground(appCtx: Context, nowMs: Long) {
        if (!reelsScreenActive) return
        val service = FocusShieldAccessibilityService.instance ?: return
        var root: AccessibilityNodeInfo? = null
        try {
            root = service.rootInActiveWindow ?: return
            val pkg = root.packageName?.toString()
            if (pkg.isNullOrBlank()) return
            if (pkg != "com.instagram.android") {
                if (!FocusShieldAccessibilityService.isTransientSystemPackage(pkg)) {
                    leaveReelsScreen(appCtx)
                }
                return
            }
            val scan = scanInstagramWindow(root, nowMs, fromScrollSettle = false)
            if (scan.isStoryViewer) {
                limitReachedGraceSignature = null
                dismissReelsBlockedOverlay()
                leaveReelsScreen(appCtx)
                return
            }
            commentsOverlayOpen = scan.isCommentsOpen
            if (!scan.isReelsViewer) {
                limitReachedGraceSignature = null
                dismissReelsBlockedOverlay()
                scheduleReelsExit(appCtx)
            } else {
                cancelPendingReelsExit()
                currentModeFullScreen = scan.isFullScreenViewer
                if (handleHardBlockIfNeeded(appCtx, scan)) {
                    return
                }
                ensureOverlayHealthy(appCtx)
                val scanId = scan.identity
                if (scanId != null) {
                    lastObservedIdentity = scanId
                    lastObservedSignature = scanId.signatureKey
                    if (!commentsOverlayOpen) {
                        evaluateAndScheduleIfUnseen(
                            context = appCtx,
                            scan = scan,
                            delayMs = if (scan.isFullScreenViewer) 220L else FEED_REEL_DWELL_MS,
                            isInitialEntry = !initialReelCountedInSession
                        )
                    }
                }
            }
        } catch (_: Throwable) {
        } finally {
            try { root?.recycle() } catch (_: Throwable) {}
        }
    }

    private fun isOverlayAttachedOrSettling(container: LinearLayout?): Boolean {
        if (container == null) return false
        if (container.isAttachedToWindow && container.windowToken != null) return true
        return SystemClock.elapsedRealtime() < overlayAttachPendingUntilElapsed
    }

    private fun ensureOverlayHealthy(context: Context) {
        val container = overlayContainer
        if (!isOverlayAttachedOrSettling(container) || container?.visibility != View.VISIBLE) {
            val todayCount = getTodayCount(context)
            val todayWatch = getTodayWatchSeconds(context) + unpersistedWatchSeconds
            showFloatingCounter(context, todayCount, todayWatch, animatePulse = false)
        }
    }

    private fun activateReelsSession(
        context: Context,
        isFullScreenViewer: Boolean,
        initialScan: ReelWindowScan? = null
    ) {
        ensureDateRollover(context)
        ensureDailyDedupLoaded(context)
        if (isReelsBlockingActive(context) &&
            SystemClock.elapsedRealtime() >= reelsBlockBackGraceUntilElapsed &&
            limitReachedGraceSignature == null
        ) {
            enforceReelsLimitBlock(context)
            return
        }
        cancelDelayedEntryProbes()
        cancelInactiveScrollSettle()
        reelsScreenActive = true
        currentModeFullScreen = isFullScreenViewer
        lastWatchVerifyTickCount = 0
        initialReelCountedInSession = false
        lastPageIndex = -1
        lastCountedPageIndex = -1
        accumulatedScrollY = 0
        lastScrollDeltaElapsedMs = 0L
        confirmedVerticalTransitionSinceCount = false
        beginSessionIfNeeded(context)
        startWatchTicker()
        val todayCount = getTodayCount(context)
        val todayWatch = getTodayWatchSeconds(context)
        showFloatingCounter(context, todayCount, todayWatch, animatePulse = false)
        if (initialScan != null) {
            evaluateAndScheduleIfUnseen(
                context = context,
                scan = initialScan,
                delayMs = if (isFullScreenViewer) INITIAL_REEL_DWELL_MS else FEED_REEL_DWELL_MS,
                isInitialEntry = true
            )
        } else {
            scheduleCandidateCount(
                context,
                delayMs = if (isFullScreenViewer) INITIAL_REEL_DWELL_MS else FEED_REEL_DWELL_MS,
                isInitialEntry = true,
                requireNonNullSignature = !isFullScreenViewer
            )
        }
        Log.i(TAG, "Instagram Reels active (fullscreen=$isFullScreenViewer); pill shown (today=$todayCount)")
    }

    fun reconcileForeground(context: Context, root: AccessibilityNodeInfo?) {
        if (context is AccessibilityService) {
            serviceContext = context
        }
        val appCtx = context.applicationContext
        appContext = appCtx
        val now = SystemClock.elapsedRealtime()
        lastInteractionRealtimeMs = now
        if (root == null) return
        ensureDateRollover(appCtx)
        val scan = scanInstagramWindow(root, now, fromScrollSettle = false)
        if (scan.isReelsViewer && !scan.isStoryViewer) {
            currentModeFullScreen = scan.isFullScreenViewer
            if (handleHardBlockIfNeeded(appCtx, scan)) {
                return
            }
            val scanId = scan.identity
            if (scanId != null) {
                lastObservedIdentity = scanId
                lastObservedSignature = scanId.signatureKey
            } else if (!scan.signature.isNullOrBlank()) {
                lastObservedSignature = scan.signature
            }
            if (!reelsScreenActive) {
                activateReelsSession(appCtx, scan.isFullScreenViewer, initialScan = scan)
            } else {
                ensureOverlayHealthy(appCtx)
            }
        } else {
            limitReachedGraceSignature = null
            dismissReelsBlockedOverlay()
            leaveReelsScreen(appCtx)
        }
    }

    fun onInstagramClosed(context: Context? = appContext) {
        cancelDelayedEntryProbes()
        cancelInactiveScrollSettle()
        cancelPostBackVerify()
        reelsBlockBackGraceUntilElapsed = 0L
        limitReachedGraceSignature = null
        val ctx = context?.applicationContext ?: appContext
        if (ctx != null) {
            leaveReelsScreen(ctx)
        } else {
            resetTransientState()
        }
        dismissReelsBlockedOverlay()
        handler.post {
            removeFloatingOverlay()
            dismissReelsBlockedOverlayImmediate()
        }
    }

    /**
     * Inspects Instagram window across ALL accounts & ALL Reel surfaces:
     * 1. Story viewer exclusion (on-screen bounds verified).
     * 2. Fast C++ ViewId lookup for full-screen / modal Clips & DM/Explore/Profile Reels.
     * 3. Bounded universal scanner handling both A/B-tested Compose Reels layouts AND
     *    inline Home Feed / Profile / Search Feed Reels watched one by one.
     */
    private fun scanInstagramWindow(
        root: AccessibilityNodeInfo?,
        nowMs: Long,
        fromScrollSettle: Boolean
    ): ReelWindowScan {
        if (root == null || root.packageName?.toString() != "com.instagram.android") {
            return ReelWindowScan(isReelsViewer = false, isFullScreenViewer = false, isStoryViewer = false, isCommentsOpen = false, signature = null)
        }

        val rootRect = Rect()
        try {
            root.getBoundsInScreen(rootRect)
        } catch (_: Throwable) {
            rootRect.set(0, 0, 1080, 2400)
        }
        val screenW = rootRect.width().coerceAtLeast(360)
        val screenH = rootRect.height().coerceAtLeast(640)
        val tmpRect = Rect()

        // Story viewer must NEVER be treated as Reels
        if (hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/reel_viewer_root") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/story_viewer_container") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/reel_viewer_media_container") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/reel_viewer_progress_bar")
        ) {
            return ReelWindowScan(isReelsViewer = false, isFullScreenViewer = false, isStoryViewer = true, isCommentsOpen = false, signature = null)
        }

        val commentEditTextVisible = hasOnScreenNodeWithId(
            root,
            rootRect,
            tmpRect,
            "com.instagram.android:id/layout_comment_thread_edittext"
        ) || hasOnScreenNodeWithId(
            root,
            rootRect,
            tmpRect,
            "com.instagram.android:id/comment_composer_parent"
        )

        // 1. Fast C++ ViewId check across full-screen / modal Instagram Reels viewer containers
        val fastPagerVisible =
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/clips_viewer_view_pager") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/clips_viewer_container") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/root_clips_layout") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/clips_viewer_recycler_view") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/clips_viewer_video_layout") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/clips_item_overlay_component") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/clips_ufi_component") ||
            hasOnScreenNodeWithId(root, rootRect, tmpRect, "com.instagram.android:id/clips_media_info_component") ||
            hasLargeOnScreenNode(root, rootRect, tmpRect, screenW, screenH, "com.instagram.android:id/clips_media_component") ||
            hasLargeOnScreenNode(root, rootRect, tmpRect, screenW, screenH, "com.instagram.android:id/clips_video_container") ||
            hasLargeOnScreenNode(root, rootRect, tmpRect, screenW, screenH, "com.instagram.android:id/clips_single_media_component")

        if (fastPagerVisible) {
            val fastVideoDesc = findCenteredOnScreenDescription(
                root,
                rootRect,
                screenH,
                "com.instagram.android:id/clips_video_container",
                "com.instagram.android:id/clips_media_component",
                "com.instagram.android:id/clips_single_media_component"
            )
            val fastAuthor = findCenteredOnScreenDescription(
                root,
                rootRect,
                screenH,
                "com.instagram.android:id/clips_author_username"
            )
            val fastCaptionDesc = findLongestCaptionInViewId(
                root,
                rootRect,
                "com.instagram.android:id/clips_caption_component",
                "com.instagram.android:id/clips_media_info_component"
            )
            val identity = ReelDeduplicationEngine.buildIdentity(
                videoDesc = fastVideoDesc,
                captionDesc = fastCaptionDesc,
                extraAnchor = fastAuthor
            )
            return ReelWindowScan(
                isReelsViewer = true,
                isFullScreenViewer = true,
                isStoryViewer = false,
                isCommentsOpen = commentEditTextVisible,
                signature = identity?.signatureKey,
                identity = identity
            )
        }

        // 2. Bounded universal traversal (covers A/B account Compose UIs AND inline Home/Search/Profile Feed Reels)
        data class Entry(val node: AccessibilityNodeInfo, val depth: Int, val owned: Boolean)
        data class FeedMediaCandidate(
            val rect: Rect,
            val desc: String?,
            val isExplicitReel: Boolean,
            val isVideoCandidate: Boolean,
            val overlapH: Int
        )
        data class AnchoredText(val rect: Rect, val text: String)

        val queue = ArrayDeque<Entry>()
        queue.add(Entry(root, 0, false))

        var specificViewer = false
        var selectedReelsTab = false
        var verticalFeed = false
        var engagementControls = false
        var commentsOverlay = commentEditTextVisible
        var storyViewer = false
        var bestFullScreenVideoDesc: String? = null
        var bestFullScreenCaptionDesc: String? = null
        var bestFullScreenAuthor: String? = null
        val mediaCandidates = mutableListOf<FeedMediaCandidate>()
        val videoCueRects = mutableListOf<Rect>()
        val feedAuthors = mutableListOf<AnchoredText>()
        val feedCaptions = mutableListOf<AnchoredText>()

        val minMediaW = (screenW * 0.56f).toInt()
        val minMediaOverlapH = (screenH * 0.22f).toInt()
        val viewZoneTop = (screenH * 0.10f).toInt()
        val viewZoneBottom = (screenH * 0.90f).toInt()
        var visited = 0

        while (queue.isNotEmpty() && visited++ < MAX_TREE_NODES) {
            val entry = queue.removeFirst()
            val node = entry.node
            try {
                val id = node.viewIdResourceName?.lowercase(Locale.ROOT).orEmpty()

                // Skip Story tray horizontal strip so story avatars never create noise
                if (id.contains("reel_tray") || id.contains("story_tray") || id.contains("tray_list")) {
                    continue
                }

                val onScreen = isNodeOnScreen(node, rootRect, tmpRect)
                if (id.isNotEmpty() && onScreen) {
                    if (listOf(
                            "story_viewer", "stories_viewer",
                            "reel_viewer_root", "reel_viewer_media", "reel_viewer_progress"
                        ).any(id::contains)
                    ) {
                        storyViewer = true
                        break
                    }
                    if (listOf(
                            "clips_viewer", "clips_video", "clips_media", "clips_item_overlay",
                            "clips_ufi", "root_clips", "reels_viewer", "reels_feed",
                            "reel_pager", "clips_pager", "reels_pager", "clips_recycler", "direct_clips"
                        ).any(id::contains)
                    ) {
                        specificViewer = true
                    }
                    if (id.contains("like") || id.contains("comment") || id.contains("share")) {
                        engagementControls = true
                    }
                    if (id.contains("layout_comment_thread") || id.contains("comment_composer_parent")) {
                        commentsOverlay = true
                    }
                }

                if (onScreen && node.isScrollable) {
                    val cls = node.className?.toString()?.lowercase(Locale.ROOT).orEmpty()
                    if (cls.contains("recycler") || cls.contains("pager") || cls.contains("viewpager")) {
                        verticalFeed = true
                    }
                }

                val textStr = node.text?.toString()?.trim().orEmpty()
                val descStr = node.contentDescription?.toString()?.trim().orEmpty()
                val combinedLower = "$textStr $descStr".trim().lowercase(Locale.ROOT)
                val descLower = descStr.lowercase(Locale.ROOT)
                val textLower = textStr.lowercase(Locale.ROOT)

                if (onScreen) {
                    if (node.isSelected && (combinedLower == "reels" || combinedLower.endsWith(" reels") || id.endsWith("clips_tab"))) {
                        selectedReelsTab = true
                    }
                    if (combinedLower == "like" || combinedLower == "comment" || combinedLower == "share" ||
                        combinedLower.startsWith("like ") || combinedLower.startsWith("comment ")
                    ) {
                        engagementControls = true
                    }

                    // Track full-screen fallback descriptors
                    if (descLower.contains("reel by ") || id.contains("clips_video") || id.contains("clips_media")) {
                        if (descStr.isNotEmpty() && (bestFullScreenVideoDesc == null || descStr.length > bestFullScreenVideoDesc.length)) {
                            bestFullScreenVideoDesc = descStr
                        }
                    } else if (id.contains("clips_author_username") && (descStr.isNotEmpty() || textStr.isNotEmpty())) {
                        bestFullScreenAuthor = descStr.ifEmpty { textStr }
                    } else if (id.contains("clips_caption") && descStr.length > 5) {
                        if (bestFullScreenCaptionDesc == null || descStr.length > bestFullScreenCaptionDesc.length) {
                            bestFullScreenCaptionDesc = descStr
                        }
                    }

                    // Collect inline feed author & caption anchors
                    if ((id.contains("row_feed_photo_profile_name") || id.contains("clips_author_username")) &&
                        (descStr.isNotEmpty() || textStr.isNotEmpty())
                    ) {
                        feedAuthors.add(AnchoredText(Rect(tmpRect), descStr.ifEmpty { textStr }))
                    } else if ((id.contains("row_feed_comment") || id.contains("row_feed_text") || id.contains("clips_caption")) &&
                        max(descStr.length, textStr.length) >= 8
                    ) {
                        val cap = if (descStr.length >= textStr.length) descStr else textStr
                        feedCaptions.add(AnchoredText(Rect(tmpRect), cap))
                    }

                    // Collect small video/audio/reel cues (mute icon, scrubber, watch on reels pill, etc.)
                    val isVideoCue =
                        descLower == "mute" || descLower == "unmute" ||
                        descLower.contains("turn sound on") || descLower.contains("turn sound off") ||
                        descLower.contains("audio muted") || descLower.contains("tap to unmute") ||
                        descLower.contains("watch on reels") || descLower.contains("watch more reels") ||
                        descLower.contains("watch again") || textLower == "reels" ||
                        id.contains("audio_control") || id.contains("sound_button") ||
                        id.contains("video_indicator") || id.contains("scrubber") ||
                        id.contains("clips_badge") || id.contains("reel_badge") ||
                        id.contains("video_subtitle")
                    if (isVideoCue && tmpRect.width() < screenW * 0.65f && tmpRect.height() < screenH * 0.25f) {
                        videoCueRects.add(Rect(tmpRect))
                    }

                    // Evaluate substantial media containers visible in viewport
                    val overlapH = (min(tmpRect.bottom, viewZoneBottom) - max(tmpRect.top, viewZoneTop)).coerceAtLeast(0)
                    val excludedChrome = id.contains("tab") || id.contains("tray") || id.contains("story") ||
                        id.contains("avatar") || id.contains("action_bar") ||
                        descLower.startsWith("create a reel") || descLower == "reels"
                    if (!excludedChrome && tmpRect.width() >= minMediaW && overlapH >= minMediaOverlapH) {
                        val isPhotoOnly = descLower.startsWith("photo by ") || descLower.startsWith("may be an image")
                        if (!isPhotoOnly) {
                            val isExplicitReel =
                                descLower.contains("reel by ") ||
                                textLower.contains("reel by ") ||
                                descLower.contains("sponsored reel") ||
                                descLower.contains("clips by ") ||
                                descLower.contains("double tap to play") ||
                                descLower.contains("watch on reels") ||
                                descLower.contains("watch more reels") ||
                                (descLower.startsWith("reel") && !descLower.startsWith("reels")) ||
                                id.contains("clips")
                            val isVideoCandidate =
                                descLower.startsWith("video by ") ||
                                id.contains("video") || id.contains("player") ||
                                id.contains("media_video") || id.contains("row_feed_photo_imageview") ||
                                id.contains("zoomable_media") || id.contains("media_group")
                            if (isExplicitReel || isVideoCandidate) {
                                val label = descStr.ifEmpty { textStr }.takeIf { it.isNotBlank() }
                                mediaCandidates.add(
                                    FeedMediaCandidate(
                                        rect = Rect(tmpRect),
                                        desc = label,
                                        isExplicitReel = isExplicitReel,
                                        isVideoCandidate = isVideoCandidate,
                                        overlapH = overlapH
                                    )
                                )
                            }
                        }
                    }
                }

                if (entry.depth < MAX_TREE_DEPTH) {
                    for (i in 0 until node.childCount) {
                        val child = try { node.getChild(i) } catch (_: Throwable) { null }
                        if (child != null) queue.add(Entry(child, entry.depth + 1, true))
                    }
                }
            } finally {
                if (entry.owned) {
                    try { node.recycle() } catch (_: Throwable) {}
                }
            }
        }
        while (queue.isNotEmpty()) {
            val rem = queue.removeFirst()
            if (rem.owned) {
                try { rem.node.recycle() } catch (_: Throwable) {}
            }
        }

        if (storyViewer) {
            return ReelWindowScan(isReelsViewer = false, isFullScreenViewer = false, isStoryViewer = true, isCommentsOpen = false, signature = null)
        }

        // Check if we found an inline Feed / Profile / Search Reel card
        val explicitCandidate = mediaCandidates
            .filter { it.isExplicitReel }
            .maxByOrNull { it.overlapH }

        val cuedVideoCandidate = if (explicitCandidate == null) {
            mediaCandidates
                .filter { cand ->
                    cand.isVideoCandidate && cand.rect.width() >= (screenW * 0.62f).toInt() && (
                        cand.desc?.lowercase(Locale.ROOT)?.startsWith("video by ") == true ||
                        videoCueRects.any { cue -> Rect.intersects(cand.rect, cue) }
                    )
                }
                .maxByOrNull { it.overlapH }
        } else null

        val bestInlineMedia = explicitCandidate ?: cuedVideoCandidate
        val fullScreenFallback = specificViewer || (selectedReelsTab && verticalFeed && engagementControls)

        if (!fullScreenFallback && bestInlineMedia == null) {
            return ReelWindowScan(isReelsViewer = false, isFullScreenViewer = false, isStoryViewer = false, isCommentsOpen = commentsOverlay, signature = null)
        }

        val scanIdentity = if (fullScreenFallback) {
            ReelDeduplicationEngine.buildIdentity(
                videoDesc = bestFullScreenVideoDesc ?: bestInlineMedia?.desc,
                captionDesc = bestFullScreenCaptionDesc,
                extraAnchor = bestFullScreenAuthor
            )
        } else {
            val media = bestInlineMedia!!
            val nearbyAuthor = feedAuthors.firstOrNull {
                it.rect.top >= media.rect.top - dpToPxVal(240f) && it.rect.bottom <= media.rect.bottom + dpToPxVal(90f)
            }?.text
            val nearbyCaption = feedCaptions.firstOrNull {
                it.rect.top >= media.rect.top - dpToPxVal(40f) && it.rect.top <= media.rect.bottom + dpToPxVal(360f)
            }?.text
            ReelDeduplicationEngine.buildIdentity(
                videoDesc = media.desc,
                captionDesc = nearbyCaption,
                extraAnchor = nearbyAuthor
            )
        }

        return ReelWindowScan(
            isReelsViewer = true,
            isFullScreenViewer = fullScreenFallback,
            isStoryViewer = false,
            isCommentsOpen = commentsOverlay,
            signature = scanIdentity?.signatureKey,
            identity = scanIdentity
        )
    }

    private fun dpToPxVal(dp: Float): Int {
        val ctx = appContext ?: serviceContext ?: return (dp * 2.5f).toInt()
        return TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, dp, ctx.resources.displayMetrics).toInt()
    }

    private fun isNodeOnScreen(node: AccessibilityNodeInfo, rootRect: Rect, tmpRect: Rect): Boolean {
        return try {
            if (!node.isVisibleToUser) return false
            node.getBoundsInScreen(tmpRect)
            if (tmpRect.isEmpty) return false
            val interLeft = max(tmpRect.left, rootRect.left)
            val interTop = max(tmpRect.top, rootRect.top)
            val interRight = min(tmpRect.right, rootRect.right)
            val interBottom = min(tmpRect.bottom, rootRect.bottom)
            (interRight - interLeft) >= 16 && (interBottom - interTop) >= 16
        } catch (_: Throwable) {
            false
        }
    }

    private fun hasOnScreenNodeWithId(
        root: AccessibilityNodeInfo,
        rootRect: Rect,
        tmpRect: Rect,
        viewId: String
    ): Boolean {
        val nodes = try {
            root.findAccessibilityNodeInfosByViewId(viewId)
        } catch (_: Throwable) {
            null
        } ?: return false
        var visible = false
        for (node in nodes) {
            try {
                if (!visible && isNodeOnScreen(node, rootRect, tmpRect)) {
                    if (tmpRect.width() >= 48 && tmpRect.height() >= 48) {
                        visible = true
                    }
                }
            } catch (_: Throwable) {
            } finally {
                try { node.recycle() } catch (_: Throwable) {}
            }
        }
        return visible
    }

    private fun hasLargeOnScreenNode(
        root: AccessibilityNodeInfo,
        rootRect: Rect,
        tmpRect: Rect,
        screenW: Int,
        screenH: Int,
        viewId: String
    ): Boolean {
        val nodes = try {
            root.findAccessibilityNodeInfosByViewId(viewId)
        } catch (_: Throwable) {
            null
        } ?: return false
        val minHeight = (screenH * 0.42f).toInt().coerceAtLeast(380)
        val minWidth = (screenW * 0.55f).toInt().coerceAtLeast(240)
        var matched = false
        for (node in nodes) {
            try {
                if (!matched && isNodeOnScreen(node, rootRect, tmpRect)) {
                    if (tmpRect.height() >= minHeight && tmpRect.width() >= minWidth) {
                        matched = true
                    }
                }
            } catch (_: Throwable) {
            } finally {
                try { node.recycle() } catch (_: Throwable) {}
            }
        }
        return matched
    }

    private fun findCenteredOnScreenDescription(
        root: AccessibilityNodeInfo,
        rootRect: Rect,
        screenH: Int,
        vararg viewIds: String
    ): String? {
        val tmpRect = Rect()
        val centerY = rootRect.top + screenH / 2
        for (viewId in viewIds) {
            val nodes = try {
                root.findAccessibilityNodeInfosByViewId(viewId)
            } catch (_: Throwable) {
                null
            } ?: continue
            var bestDesc: String? = null
            var bestDist = Int.MAX_VALUE
            for (node in nodes) {
                try {
                    if (isNodeOnScreen(node, rootRect, tmpRect)) {
                        val d = node.contentDescription?.toString()?.trim()
                        val t = node.text?.toString()?.trim()
                        val candidate = if (!d.isNullOrEmpty()) d else t
                        if (!candidate.isNullOrEmpty()) {
                            val dist = abs(tmpRect.centerY() - centerY)
                            if (bestDesc == null || dist < bestDist) {
                                bestDesc = candidate
                                bestDist = dist
                            }
                        }
                    }
                } catch (_: Throwable) {
                } finally {
                    try { node.recycle() } catch (_: Throwable) {}
                }
            }
            if (!bestDesc.isNullOrEmpty()) return bestDesc
        }
        return null
    }

    private fun findLongestCaptionInViewId(
        root: AccessibilityNodeInfo,
        rootRect: Rect,
        vararg viewIds: String
    ): String? {
        var best: String? = null
        val tmpRect = Rect()
        for (viewId in viewIds) {
            val nodes = try {
                root.findAccessibilityNodeInfosByViewId(viewId)
            } catch (_: Throwable) {
                null
            } ?: continue
            for (node in nodes) {
                try {
                    if (isNodeOnScreen(node, rootRect, tmpRect)) {
                        val sub = extractLongestSubtreeDescription(node, 28)
                        if (!sub.isNullOrEmpty() && (best == null || sub.length > best.length)) {
                            best = sub
                        }
                    }
                } catch (_: Throwable) {
                } finally {
                    try { node.recycle() } catch (_: Throwable) {}
                }
            }
        }
        return best
    }

    private fun extractLongestSubtreeDescription(rootNode: AccessibilityNodeInfo, maxNodes: Int): String? {
        data class Item(val node: AccessibilityNodeInfo, val owned: Boolean)
        val queue = ArrayDeque<Item>()
        queue.add(Item(rootNode, false))
        var best: String? = null
        var visited = 0
        while (queue.isNotEmpty() && visited++ < maxNodes) {
            val item = queue.removeFirst()
            val n = item.node
            try {
                if (n.isVisibleToUser) {
                    val d = n.contentDescription?.toString()?.trim()
                    val t = n.text?.toString()?.trim()
                    val cand = if (!d.isNullOrEmpty()) d else t
                    if (!cand.isNullOrEmpty() && cand.length > 5 &&
                        !cand.equals("Follow", ignoreCase = true) &&
                        !cand.startsWith("Profile picture of", ignoreCase = true) &&
                        (best == null || cand.length > best.length)
                    ) {
                        best = cand
                    }
                    for (i in 0 until n.childCount) {
                        val c = try { n.getChild(i) } catch (_: Throwable) { null }
                        if (c != null) queue.add(Item(c, true))
                    }
                }
            } finally {
                if (item.owned) {
                    try { n.recycle() } catch (_: Throwable) {}
                }
            }
        }
        while (queue.isNotEmpty()) {
            val rem = queue.removeFirst()
            if (rem.owned) {
                try { rem.node.recycle() } catch (_: Throwable) {}
            }
        }
        return best
    }

    @Synchronized
    private fun ensureDailyDedupLoaded(context: Context) {
        val today = todayKey()
        if (dedupLoadedDate == today) return
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val storedDate = prefs.getString(KEY_DEDUP_DATE_V1, null)
        if (storedDate == today) {
            val rawJson = prefs.getString(KEY_DEDUP_ENTRIES_V1, null)
            val restored = mutableListOf<String>()
            if (!rawJson.isNullOrBlank()) {
                try {
                    val arr = JSONArray(rawJson)
                    for (i in 0 until arr.length()) {
                        arr.optString(i).takeIf { it.isNotEmpty() }?.let(restored::add)
                    }
                } catch (_: Throwable) {
                }
            }
            dedupState.restoreSerializedEntries(restored)
        } else {
            dedupState.clearAll()
            prefs.edit()
                .putString(KEY_DEDUP_DATE_V1, today)
                .remove(KEY_DEDUP_ENTRIES_V1)
                .apply()
        }
        dedupLoadedDate = today
    }

    private fun persistDedupEntriesAsync(context: Context) {
        val arr = JSONArray()
        for (line in dedupState.exportSerializedEntries()) {
            arr.put(line)
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
            .putString(KEY_DEDUP_DATE_V1, todayKey())
            .putString(KEY_DEDUP_ENTRIES_V1, arr.toString())
            .apply()
    }

    @Synchronized
    private fun evaluateAndScheduleIfUnseen(
        context: Context,
        scan: ReelWindowScan,
        delayMs: Long,
        isInitialEntry: Boolean
    ) {
        if (!reelsScreenActive || commentsOverlayOpen || !scan.isReelsViewer || scan.isStoryViewer) {
            return
        }
        ensureDateRollover(context)
        ensureDailyDedupLoaded(context)

        val decision = dedupState.peekDecision(
            incoming = scan.identity,
            pageIndex = lastPageIndex,
            lastCountedPageIndex = lastCountedPageIndex,
            confirmedVerticalTransition = confirmedVerticalTransitionSinceCount,
            isInitialEntry = isInitialEntry
        )

        when (decision) {
            ReelDeduplicationEngine.CountDecision.IGNORE -> {
                if (scan.identity != null) {
                    // User landed back on or lingered on an already-counted Reel
                    initialReelCountedInSession = true
                    confirmedVerticalTransitionSinceCount = false
                    cancelCandidateCount()
                }
            }
            ReelDeduplicationEngine.CountDecision.ENRICH_EXISTING -> {
                val updated = dedupState.tryEnrichCurrentViewport(
                    incoming = scan.identity,
                    pageIndex = lastPageIndex,
                    confirmedVerticalTransition = confirmedVerticalTransitionSinceCount
                )
                if (updated) {
                    persistDedupEntriesAsync(context)
                }
                initialReelCountedInSession = true
                confirmedVerticalTransitionSinceCount = false
                cancelCandidateCount()
            }
            ReelDeduplicationEngine.CountDecision.COUNT_NEW -> {
                val requireMeta = !isInitialEntry && scan.identity != null
                scheduleCandidateCount(
                    context = context,
                    delayMs = delayMs,
                    isInitialEntry = isInitialEntry,
                    requireNonNullSignature = requireMeta
                )
            }
        }
    }

    private fun isPrimaryPagerScrollEvent(context: Context, event: AccessibilityEvent): Boolean {
        val cls = event.className?.toString()?.lowercase(Locale.ROOT).orEmpty()
        if (cls.contains("horizontalscroll") ||
            cls.contains("seekbar") ||
            cls.contains("progressbar")
        ) {
            return false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val dx = abs(event.scrollDeltaX)
            val dy = abs(event.scrollDeltaY)
            if (dx > 0 && dx >= dy) {
                return false
            }
        }
        if (currentModeFullScreen && event.fromIndex >= 0 && event.toIndex >= 0 && event.fromIndex != event.toIndex) {
            // Check once per discrete page snap that the scrolling container occupies >= 45% of screen height
            val src = try {
                event.source
            } catch (_: Throwable) {
                null
            }
            if (src != null) {
                try {
                    val rect = Rect()
                    src.getBoundsInScreen(rect)
                    val screenH = context.resources.displayMetrics.heightPixels.coerceAtLeast(640)
                    if (!rect.isEmpty && rect.height() < (screenH * 0.45f).toInt()) {
                        return false
                    }
                } catch (_: Throwable) {
                } finally {
                    try { src.recycle() } catch (_: Throwable) {}
                }
            }
        }
        return true
    }

    private fun handleScroll(context: Context, event: AccessibilityEvent) {
        if (!isPrimaryPagerScrollEvent(context, event)) return

        val nowElapsed = SystemClock.elapsedRealtime()
        val from = event.fromIndex
        val to = event.toIndex
        val deltaY = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) event.scrollDeltaY else 0
        val blockActive = !commentsOverlayOpen && isReelsBlockingActive(context)

        if (currentModeFullScreen && from >= 0 && to >= 0 && from != to) {
            if (lastPageIndex == -1) {
                lastPageIndex = to
                lastCountedPageIndex = to
                if (blockActive && limitReachedGraceSignature == null &&
                    nowElapsed >= reelsBlockBackGraceUntilElapsed
                ) {
                    enforceReelsLimitBlock(context)
                }
                return
            }
            if (to == lastPageIndex || to == lastCountedPageIndex) return
            lastPageIndex = to
            accumulatedScrollY = 0
            lastScrollDeltaElapsedMs = nowElapsed
            confirmedVerticalTransitionSinceCount = true
            limitReachedGraceSignature = null
            if (blockActive && nowElapsed >= reelsBlockBackGraceUntilElapsed) {
                enforceReelsLimitBlock(context)
                return
            }
            scheduleScrollSettle(context)
            return
        }

        if (deltaY != 0) {
            val absDeltaY = abs(deltaY)
            // Ignore sub-threshold zoom/touch micro-jitter
            if (absDeltaY < MIN_SINGLE_SCROLL_DELTA_PX) return

            // Decay accumulated delta when separate tiny touches are spaced far apart
            if (lastScrollDeltaElapsedMs > 0L &&
                nowElapsed - lastScrollDeltaElapsedMs > SCROLL_ACCUMULATION_DECAY_MS
            ) {
                accumulatedScrollY = 0
            }
            lastScrollDeltaElapsedMs = nowElapsed
            accumulatedScrollY = (accumulatedScrollY + absDeltaY).coerceAtMost(10_000)

            if (currentModeFullScreen && blockActive &&
                (limitReachedGraceSignature == null || accumulatedScrollY >= 90 || absDeltaY >= 55) &&
                nowElapsed >= reelsBlockBackGraceUntilElapsed
            ) {
                limitReachedGraceSignature = null
                accumulatedScrollY = 0
                enforceReelsLimitBlock(context)
                return
            }
            val threshold = if (currentModeFullScreen) MIN_SCROLL_DISTANCE_PX else 180
            if (accumulatedScrollY >= threshold) {
                confirmedVerticalTransitionSinceCount = true
                if (!currentModeFullScreen && !commentsOverlayOpen) {
                    limitReachedGraceSignature = null
                }
                scheduleScrollSettle(context)
            }
        } else if (!currentModeFullScreen && from >= 0 && to >= 0 && from != to) {
            // Home/Profile Feed RecyclerView without scrollDeltaY -> inspect on settle
            confirmedVerticalTransitionSinceCount = true
            if (!commentsOverlayOpen) {
                limitReachedGraceSignature = null
            }
            scheduleScrollSettle(context)
        }
    }

    private fun scheduleScrollSettle(context: Context) {
        scrollGestureScheduled = true
        scrollSettleRunnable?.let(handler::removeCallbacks)
        val runnable = Runnable {
            scrollSettleRunnable = null
            if (!reelsScreenActive || !scrollGestureScheduled) return@Runnable
            accumulatedScrollY = 0
            scrollGestureScheduled = false

            // Perform ONE lightweight post-scroll check now that the swipe has settled
            var root: AccessibilityNodeInfo? = null
            val scan = try {
                root = FocusShieldAccessibilityService.instance?.rootInActiveWindow
                if (root == null) return@Runnable
                scanInstagramWindow(root, SystemClock.elapsedRealtime(), fromScrollSettle = true)
            } catch (_: Throwable) {
                return@Runnable
            } finally {
                try { root?.recycle() } catch (_: Throwable) {}
            }

            if (scan.isStoryViewer) {
                limitReachedGraceSignature = null
                dismissReelsBlockedOverlay()
                leaveReelsScreen(context)
                return@Runnable
            }
            commentsOverlayOpen = scan.isCommentsOpen
            if (!scan.isReelsViewer) {
                limitReachedGraceSignature = null
                dismissReelsBlockedOverlay()
                scheduleReelsExit(context)
                return@Runnable
            }
            cancelPendingReelsExit()
            currentModeFullScreen = scan.isFullScreenViewer
            if (handleHardBlockIfNeeded(context, scan)) {
                return@Runnable
            }
            ensureOverlayHealthy(context)
            if (scan.isCommentsOpen) return@Runnable

            val scanId = scan.identity
            if (scanId != null) {
                lastObservedIdentity = scanId
                lastObservedSignature = scanId.signatureKey
            }

            // Never trigger a false count if metadata vanished (e.g. zoom) unless primary page actually snapped
            val explicitPagerMoved = scan.isFullScreenViewer &&
                lastPageIndex >= 0 &&
                lastPageIndex != lastCountedPageIndex
            if (scanId == null && !explicitPagerMoved) {
                confirmedVerticalTransitionSinceCount = false
                return@Runnable
            }

            evaluateAndScheduleIfUnseen(
                context = context,
                scan = scan,
                delayMs = if (scan.isFullScreenViewer) SCROLL_SETTLE_DWELL_MS else FEED_REEL_DWELL_MS,
                isInitialEntry = !initialReelCountedInSession
            )
        }
        scrollSettleRunnable = runnable
        handler.postDelayed(runnable, SCROLL_SETTLE_MS)
    }

    private fun scheduleCandidateCount(
        context: Context,
        delayMs: Long,
        isInitialEntry: Boolean,
        requireNonNullSignature: Boolean = false
    ) {
        candidateCountRunnable?.let(handler::removeCallbacks)
        val gen = ++pendingCandidateGeneration
        val runnable = Runnable {
            commitQualifiedReelIfEligible(
                context = context,
                expectedGeneration = gen,
                isInitialEntry = isInitialEntry,
                requireNonNullSignature = requireNonNullSignature
            )
        }
        candidateCountRunnable = runnable
        handler.postDelayed(runnable, delayMs)
    }

    @Synchronized
    private fun commitQualifiedReelIfEligible(
        context: Context,
        expectedGeneration: Long,
        isInitialEntry: Boolean,
        requireNonNullSignature: Boolean
    ) {
        candidateCountRunnable = null
        if (expectedGeneration != pendingCandidateGeneration) return
        if (!reelsScreenActive || commentsOverlayOpen) return

        val identity = lastObservedIdentity
        val sig = identity?.signatureKey ?: lastObservedSignature
        ensureDateRollover(context)
        ensureDailyDedupLoaded(context)

        if (isReelsBlockingActive(context)) {
            val liveScan = ReelWindowScan(
                isReelsViewer = true,
                isFullScreenViewer = currentModeFullScreen,
                isStoryViewer = false,
                isCommentsOpen = commentsOverlayOpen,
                signature = sig,
                identity = identity
            )
            if (!isLimitGraceValid(liveScan)) {
                limitReachedGraceSignature = null
                enforceReelsLimitBlock(context)
            }
            return
        }

        if (requireNonNullSignature && identity == null && sig.isNullOrBlank()) {
            return
        }

        val nowElapsed = SystemClock.elapsedRealtime()
        if (lastCountElapsedMs > 0L && nowElapsed - lastCountElapsedMs < MIN_COUNT_INTERVAL_MS) {
            return
        }

        val decision = dedupState.evaluateCandidate(
            incoming = identity,
            pageIndex = lastPageIndex,
            lastCountedPageIndex = lastCountedPageIndex,
            confirmedVerticalTransition = confirmedVerticalTransitionSinceCount,
            isInitialEntry = isInitialEntry
        )

        if (decision != ReelDeduplicationEngine.CountDecision.COUNT_NEW) {
            if (decision == ReelDeduplicationEngine.CountDecision.ENRICH_EXISTING) {
                persistDedupEntriesAsync(context)
            }
            initialReelCountedInSession = true
            confirmedVerticalTransitionSinceCount = false
            return
        }

        persistDedupEntriesAsync(context)
        initialReelCountedInSession = true
        confirmedVerticalTransitionSinceCount = false
        lastCountElapsedMs = nowElapsed
        if (!sig.isNullOrBlank()) {
            lastCountedSignature = sig
        }
        if (lastPageIndex >= 0) {
            lastCountedPageIndex = lastPageIndex
        }

        val dailyLimit = getDailyReelsLimit(context)
        val prevCount = getTodayCount(context)
        flushWatchTime(context)
        val todayCount = recordQualifiedReel(context)
        val todayWatch = getTodayWatchSeconds(context)
        if (prevCount < dailyLimit && todayCount >= dailyLimit && isLimitEnabled(context)) {
            limitReachedGraceSignature = sig?.takeIf { it.isNotBlank() } ?: "__PAGE_${lastCountedPageIndex}__"
            limitReachedGraceIdentity = identity
            Log.i(TAG, "Daily Reels limit ($dailyLimit) reached on reel #$todayCount; next reel will be blocked")
        }
        Log.i(TAG, "Qualified Reel counted (key=${sig ?: "fallback"}); today=$todayCount watchSec=$todayWatch mode=${if (currentModeFullScreen) "fullscreen" else "feed"}")
        showFloatingCounter(context, todayCount, todayWatch, animatePulse = true)
    }

    private fun cancelCandidateCount() {
        pendingCandidateGeneration++
        candidateCountRunnable?.let(handler::removeCallbacks)
        candidateCountRunnable = null
    }

    private fun cancelScrollSettle() {
        scrollSettleRunnable?.let(handler::removeCallbacks)
        scrollSettleRunnable = null
        scrollGestureScheduled = false
    }

    private fun startWatchTicker() {
        lastWatchTickRealtimeMs = SystemClock.elapsedRealtime()
        handler.removeCallbacks(watchTimeTicker)
        handler.postDelayed(watchTimeTicker, WATCH_TICK_INTERVAL_MS)
    }

    private fun stopWatchTicker(context: Context?) {
        handler.removeCallbacks(watchTimeTicker)
        val now = SystemClock.elapsedRealtime()
        if (lastWatchTickRealtimeMs > 0L) {
            val deltaSec = ((now - lastWatchTickRealtimeMs) / 1000L).toInt().coerceIn(0, 5)
            unpersistedWatchSeconds += deltaSec
            lastWatchTickRealtimeMs = 0L
        }
        if (context != null && unpersistedWatchSeconds > 0) {
            flushWatchTime(context)
        }
    }

    @Synchronized
    private fun flushWatchTime(context: Context) {
        val secondsToAdd = unpersistedWatchSeconds
        if (secondsToAdd <= 0) return
        unpersistedWatchSeconds = 0

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val dailyWatch = readDailyIntMap(prefs, KEY_DAILY_WATCH_SECONDS)
        val key = todayKey()
        dailyWatch[key] = (dailyWatch[key] ?: 0) + secondsToAdd
        pruneOldDays(dailyWatch)

        val oldTotalWatch = prefs.getInt(KEY_TOTAL_WATCH_SECONDS, (dailyWatch.values.sum() - secondsToAdd).coerceAtLeast(0))
        val oldSessionWatch = prefs.getInt(KEY_SESSION_WATCH_SECONDS, 0)

        prefs.edit()
            .putString(KEY_DAILY_WATCH_SECONDS, JSONObject(dailyWatch as Map<*, *>).toString())
            .putInt(KEY_TOTAL_WATCH_SECONDS, oldTotalWatch + secondsToAdd)
            .putInt(KEY_SESSION_WATCH_SECONDS, oldSessionWatch + secondsToAdd)
            .apply()
    }

    private fun scheduleReelsExit(context: Context) {
        if (reelsExitRunnable != null) return
        val runnable = Runnable {
            reelsExitRunnable = null
            leaveReelsScreen(context)
        }
        reelsExitRunnable = runnable
        handler.postDelayed(runnable, REELS_EXIT_GRACE_MS)
    }

    private fun cancelPendingReelsExit() {
        reelsExitRunnable?.let(handler::removeCallbacks)
        reelsExitRunnable = null
    }

    private fun leaveReelsScreen(context: Context) {
        cancelPendingReelsExit()
        cancelCandidateCount()
        cancelScrollSettle()
        stopWatchTicker(context)
        if (reelsScreenActive) {
            Log.i(TAG, "Instagram Reels viewer exited")
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                .putBoolean(KEY_SESSION_ACTIVE, false)
                .apply()
        }
        resetTransientState()
        removeFloatingOverlay()
    }

    private fun resetTransientState() {
        cancelDelayedEntryProbes()
        cancelInactiveScrollSettle()
        cancelPendingReelsExit()
        cancelCandidateCount()
        cancelScrollSettle()
        handler.removeCallbacks(watchTimeTicker)
        lastWatchTickRealtimeMs = 0L
        reelsScreenActive = false
        currentModeFullScreen = true
        commentsOverlayOpen = false
        initialReelCountedInSession = false
        dedupState.onTransientViewportLeave()
        lastObservedIdentity = null
        lastObservedSignature = null
        lastCountedSignature = null
        lastPageIndex = -1
        lastCountedPageIndex = -1
        accumulatedScrollY = 0
        lastScrollDeltaElapsedMs = 0L
        confirmedVerticalTransitionSinceCount = false
        limitReachedGraceSignature = null
    }

    private fun beginSessionIfNeeded(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_SESSION_ACTIVE, false)) {
            prefs.edit()
                .putBoolean(KEY_SESSION_ACTIVE, true)
                .putInt(KEY_SESSION_COUNT, 0)
                .putInt(KEY_SESSION_WATCH_SECONDS, 0)
                .putLong(KEY_SESSION_STARTED_AT, System.currentTimeMillis())
                .apply()
        }
    }

    @Synchronized
    private fun recordQualifiedReel(context: Context): Int {
        ensureDateRollover(context)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val counts = readDailyCounts(prefs)
        val key = todayKey()
        val today = (counts[key] ?: 0) + 1
        counts[key] = today
        pruneOldDays(counts)

        val oldTotal = prefs.getInt(KEY_TOTAL_COUNT, (counts.values.sum() - 1).coerceAtLeast(0))
        prefs.edit()
            .putString(KEY_DAILY_COUNTS, JSONObject(counts as Map<*, *>).toString())
            .putInt(KEY_TOTAL_COUNT, oldTotal + 1)
            .putInt(KEY_SESSION_COUNT, prefs.getInt(KEY_SESSION_COUNT, 0) + 1)
            .putLong(KEY_LAST_COUNT_AT, System.currentTimeMillis())
            .putBoolean(KEY_SESSION_ACTIVE, true)
            .commit()
        return today
    }

    private fun getTodayCount(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return readDailyCounts(prefs)[todayKey()] ?: 0
    }

    private fun getTodayWatchSeconds(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return readDailyIntMap(prefs, KEY_DAILY_WATCH_SECONDS)[todayKey()] ?: 0
    }

    fun getStats(context: Context, accessibilityEnabled: Boolean, serviceBound: Boolean): Map<String, Any> {
        if (reelsScreenActive) {
            flushWatchTime(context)
        }
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val counts = readDailyCounts(prefs)
        val watchSeconds = readDailyIntMap(prefs, KEY_DAILY_WATCH_SECONDS)
        pruneOldDays(counts)
        pruneOldDays(watchSeconds)

        val today = todayKey()
        val yesterday = yesterdayKey()
        val todayCount = counts[today] ?: 0
        val yesterdayCount = counts[yesterday] ?: 0
        val totalCount = prefs.getInt(KEY_TOTAL_COUNT, counts.values.sum()).coerceAtLeast(counts.values.sum())

        val todayWatchSec = watchSeconds[today] ?: 0
        val yesterdayWatchSec = watchSeconds[yesterday] ?: 0
        val totalWatchSec = prefs.getInt(KEY_TOTAL_WATCH_SECONDS, watchSeconds.values.sum())
            .coerceAtLeast(watchSeconds.values.sum())

        val rolledOver = ensureDateRollover(context)
        val freshPrefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val limitEnabled = isLimitEnabled(context)
        val dailyLimit = getDailyReelsLimit(context)
        val effectiveTodayCount = if (rolledOver) getTodayCount(context) else todayCount
        val effectiveTodayWatch = if (rolledOver) getTodayWatchSeconds(context) else todayWatchSec
        val remainingReels = (dailyLimit - effectiveTodayCount).coerceAtLeast(0)
        val limitReached = effectiveTodayCount >= dailyLimit
        val isBlockingActive = limitEnabled && limitReached

        return mapOf(
            "todayCount" to effectiveTodayCount,
            "yesterdayCount" to yesterdayCount,
            "totalCount" to totalCount,
            "todayWatchSeconds" to effectiveTodayWatch,
            "yesterdayWatchSeconds" to yesterdayWatchSec,
            "totalWatchSeconds" to totalWatchSec,
            "sessionCount" to freshPrefs.getInt(KEY_SESSION_COUNT, 0),
            "sessionWatchSeconds" to freshPrefs.getInt(KEY_SESSION_WATCH_SECONDS, 0),
            "sessionActive" to freshPrefs.getBoolean(KEY_SESSION_ACTIVE, false),
            "sessionStartedAt" to freshPrefs.getLong(KEY_SESSION_STARTED_AT, 0L),
            "dailyCounts" to counts,
            "dailyWatchSeconds" to watchSeconds,
            "isMonitoring" to serviceBound,
            "hasAccessibilityPermission" to accessibilityEnabled,
            "reelsScreenActive" to reelsScreenActive,
            "limitEnabled" to limitEnabled,
            "dailyLimit" to dailyLimit,
            "remainingReels" to remainingReels,
            "limitReached" to limitReached,
            "isBlockingActive" to isBlockingActive
        )
    }

    /** Returns whether the dedicated Daily Reels Limit blocker is enabled. Independent from Focus Mode. */
    fun isLimitEnabled(context: Context): Boolean {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getBoolean(KEY_REELS_LIMIT_ENABLED, false)
    }

    /** Returns the user-configured daily Reels consumption limit, clamped cleanly to [MIN..MAX]. */
    fun getDailyReelsLimit(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getInt(KEY_DAILY_REELS_LIMIT, DEFAULT_DAILY_REELS_LIMIT)
            .coerceIn(MIN_DAILY_REELS_LIMIT, MAX_DAILY_REELS_LIMIT)
    }

    /** Returns true once today's Reel count reaches or exceeds the configured daily limit. */
    fun isReelsLimitReached(context: Context): Boolean {
        ensureDateRollover(context)
        return getTodayCount(context) >= getDailyReelsLimit(context)
    }

    /** Returns true when blocking should enforce right now (toggle ON and daily limit reached). */
    fun isReelsBlockingActive(context: Context): Boolean {
        return isLimitEnabled(context) && isReelsLimitReached(context)
    }

    /**
     * Persists limit toggle & goal synchronously so changes survive app kills and device reboots,
     * and immediately activates or clears hard-blocking without interfering with Focus Mode.
     */
    fun setReelsLimitConfig(context: Context, enabled: Boolean, dailyLimit: Int) {
        val appCtx = context.applicationContext
        appContext = appCtx
        val clampedLimit = dailyLimit.coerceIn(MIN_DAILY_REELS_LIMIT, MAX_DAILY_REELS_LIMIT)
        ensureDateRollover(appCtx)
        val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean(KEY_REELS_LIMIT_ENABLED, enabled)
            .putInt(KEY_DAILY_REELS_LIMIT, clampedLimit)
            .putString(KEY_LAST_ACTIVE_DATE, todayKey())
            .commit()

        limitReachedGraceSignature = null
        reelsBlockBackGraceUntilElapsed = 0L
        cancelPostBackVerify()

        if (!isReelsBlockingActive(appCtx)) {
            dismissReelsBlockedOverlay()
        } else {
            handler.post {
                if (isReelsBlockingActive(appCtx)) {
                    probeActiveWindowNow(appCtx, bypassActiveCheck = true)
                }
            }
        }
        Log.i(TAG, "Reels limit updated: enabled=$enabled limit=$clampedLimit today=${getTodayCount(appCtx)}")
    }

    /** Detects midnight date changes, resets active daily session state, and lifts prior-day blocks. */
    @Synchronized
    private fun ensureDateRollover(context: Context): Boolean {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val today = todayKey()
        val lastDate = prefs.getString(KEY_LAST_ACTIVE_DATE, null)
        if (lastDate == today) return false

        if (lastDate == null) {
            prefs.edit().putString(KEY_LAST_ACTIVE_DATE, today).commit()
            return false
        }

        prefs.edit()
            .putString(KEY_LAST_ACTIVE_DATE, today)
            .putBoolean(KEY_SESSION_ACTIVE, false)
            .putInt(KEY_SESSION_COUNT, 0)
            .putInt(KEY_SESSION_WATCH_SECONDS, 0)
            .putLong(KEY_SESSION_STARTED_AT, 0L)
            .putString(KEY_DEDUP_DATE_V1, today)
            .remove(KEY_DEDUP_ENTRIES_V1)
            .commit()

        limitReachedGraceSignature = null
        reelsBlockBackGraceUntilElapsed = 0L
        cancelPostBackVerify()
        dedupState.clearAll()
        dedupLoadedDate = today
        lastObservedIdentity = null
        lastObservedSignature = null
        lastCountedSignature = null
        confirmedVerticalTransitionSinceCount = false
        lastPageIndex = -1
        lastCountedPageIndex = -1
        accumulatedScrollY = 0
        lastScrollDeltaElapsedMs = 0L
        dismissReelsBlockedOverlay()
        Log.i(TAG, "Reels daily counter rolled over ($lastDate -> $today)")
        return true
    }

    private fun isLimitGraceValid(scan: ReelWindowScan): Boolean {
        val grace = limitReachedGraceSignature ?: return false
        if (grace.startsWith("__PAGE_")) {
            return lastPageIndex == lastCountedPageIndex
        }
        if (scan.isCommentsOpen && (lastObservedSignature == grace || lastCountedSignature == grace)) {
            return true
        }
        val graceId = limitReachedGraceIdentity
        val scanId = scan.identity
        if (graceId != null && scanId != null) {
            return ReelDeduplicationEngine.areLikelySameReel(
                graceId,
                scanId,
                allowCaptionOnlySplit = confirmedVerticalTransitionSinceCount
            )
        }
        return !scan.signature.isNullOrBlank() && scan.signature == grace
    }

    /**
     * Checks if hard-blocking must lock the current Reels surface.
     * Allows only the exact Reel that crossed the limit until user scrolls or navigates;
     * blocks immediately (0ms) on every subsequent Reel or re-entry while limit is exhausted.
     */
    private fun handleHardBlockIfNeeded(appCtx: Context, scan: ReelWindowScan): Boolean {
        ensureDateRollover(appCtx)
        if (!isReelsBlockingActive(appCtx)) {
            if (reelsBlockedOverlayView != null) {
                dismissReelsBlockedOverlay()
            }
            return false
        }
        if (SystemClock.elapsedRealtime() < reelsBlockBackGraceUntilElapsed) {
            return false
        }
        if (limitReachedGraceSignature != null && isLimitGraceValid(scan)) {
            return false
        }
        limitReachedGraceSignature = null
        enforceReelsLimitBlock(appCtx)
        return true
    }

    private fun enforceReelsLimitBlock(context: Context) {
        val appCtx = context.applicationContext
        appContext = appCtx
        val runBlock = Runnable {
            showOrUpdateReelsBlockedOverlay(appCtx)
        }
        if (Looper.myLooper() == Looper.getMainLooper()) {
            runBlock.run()
        } else {
            handler.post(runBlock)
        }
    }

    private fun showOrUpdateReelsBlockedOverlay(appCtx: Context) {
        cancelPendingReelsExit()
        cancelCandidateCount()
        cancelScrollSettle()
        if (reelsScreenActive) {
            stopWatchTicker(appCtx)
            appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                .putBoolean(KEY_SESSION_ACTIVE, false)
                .apply()
            reelsScreenActive = false
        }
        removeFloatingOverlay()

        val todayCount = getTodayCount(appCtx)
        val dailyLimit = getDailyReelsLimit(appCtx)
        val remaining = (dailyLimit - todayCount).coerceAtLeast(0)
        val countLabel = "$todayCount / $dailyLimit"
        val subtitleLabel = "Watched today ($remaining remaining) • Resets at midnight"

        val existing = reelsBlockedOverlayView
        if (existing != null) {
            if (existing.isAttachedToWindow && existing.windowToken != null) {
                reelsBlockedOverlayCountView?.text = countLabel
                reelsBlockedOverlaySubtitleView?.text = subtitleLabel
                existing.visibility = View.VISIBLE
                return
            }
            dismissReelsBlockedOverlayImmediate()
        }

        val service = FocusShieldAccessibilityService.instance ?: (serviceContext as? AccessibilityService)
        val hostCtx: Context
        val windowType: Int
        if (service != null) {
            hostCtx = service
            windowType = WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && Settings.canDrawOverlays(appCtx)) {
            hostCtx = appCtx
            windowType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            }
        } else {
            Log.w(TAG, "Unable to show Reels hard-block overlay: accessibility service not bound and overlay permission missing")
            return
        }

        val wm = hostCtx.getSystemService(Context.WINDOW_SERVICE) as? WindowManager ?: return
        val layoutParams = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            windowType,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.CENTER
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }

        val statusBarPad = getStatusBarHeightPx(hostCtx)
        val customRoot = CustomBlockingMediaManager.buildCustomBlockingRoot(hostCtx) {
            handleReelsBlockBackAction(appCtx)
        }
        val root: FrameLayout = customRoot ?: object : FrameLayout(hostCtx) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode == KeyEvent.KEYCODE_BACK) {
                    if (event.action == KeyEvent.ACTION_UP) {
                        handleReelsBlockBackAction(appCtx)
                    }
                    return true
                }
                return super.dispatchKeyEvent(event)
            }
        }.apply {
            setBackgroundColor(Color.parseColor("#F509090D"))
            isClickable = true
            isFocusable = true
            isFocusableInTouchMode = true
            setPadding(
                blockDp(hostCtx, 22f),
                statusBarPad + blockDp(hostCtx, 24f),
                blockDp(hostCtx, 22f),
                blockDp(hostCtx, 32f)
            )
        }

        val maxCardWidth = min(
            hostCtx.resources.displayMetrics.widthPixels - blockDp(hostCtx, 40f),
            blockDp(hostCtx, 380f)
        ).coerceAtLeast(blockDp(hostCtx, 260f))

        val card = LinearLayout(hostCtx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = createBlockBg(
                fillColor = Color.parseColor("#141419"),
                strokeColor = Color.parseColor("#2A2A35"),
                radiusPx = blockDp(hostCtx, 24f).toFloat(),
                strokeWidthPx = blockDp(hostCtx, 1f)
            )
            setPadding(
                blockDp(hostCtx, 24f),
                blockDp(hostCtx, 26f),
                blockDp(hostCtx, 24f),
                blockDp(hostCtx, 24f)
            )
        }

        val badge = TextView(hostCtx).apply {
            text = "REELS GUARD • HARD BLOCKED"
            setTextColor(Color.parseColor("#F87171"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 10.5f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.08f
            gravity = Gravity.CENTER
            background = createBlockBg(
                fillColor = Color.parseColor("#26EF4444"),
                strokeColor = Color.parseColor("#55EF4444"),
                radiusPx = blockDp(hostCtx, 999f).toFloat(),
                strokeWidthPx = blockDp(hostCtx, 1f)
            )
            setPadding(
                blockDp(hostCtx, 14f),
                blockDp(hostCtx, 6f),
                blockDp(hostCtx, 14f),
                blockDp(hostCtx, 6f)
            )
        }
        card.addView(badge, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ))

        val title = TextView(hostCtx).apply {
            text = "Daily Reels Limit Reached"
            setTextColor(Color.parseColor("#FAFAFA"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 21f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        card.addView(title, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            topMargin = blockDp(hostCtx, 16f)
        })

        val description = TextView(hostCtx).apply {
            text = "You've hit your daily Instagram Reels goal. Further Reels are locked across all tabs and links until tomorrow's reset or until you disable blocking in Areté."
            setTextColor(Color.parseColor("#A1A1AA"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            setLineSpacing(0f, 1.25f)
            gravity = Gravity.CENTER
        }
        card.addView(description, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            topMargin = blockDp(hostCtx, 10f)
        })

        val statsBox = LinearLayout(hostCtx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = createBlockBg(
                fillColor = Color.parseColor("#1D1D25"),
                strokeColor = Color.parseColor("#2E2E3A"),
                radiusPx = blockDp(hostCtx, 16f).toFloat(),
                strokeWidthPx = blockDp(hostCtx, 1f)
            )
            setPadding(
                blockDp(hostCtx, 16f),
                blockDp(hostCtx, 16f),
                blockDp(hostCtx, 16f),
                blockDp(hostCtx, 16f)
            )
        }

        val statsHeader = TextView(hostCtx).apply {
            text = "TODAY'S REELS CONSUMPTION"
            setTextColor(Color.parseColor("#71717A"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 10f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.08f
            gravity = Gravity.CENTER
        }
        statsBox.addView(statsHeader)

        val countView = TextView(hostCtx).apply {
            text = countLabel
            setTextColor(Color.parseColor("#F87171"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 28f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        statsBox.addView(countView, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            topMargin = blockDp(hostCtx, 4f)
        })

        val subView = TextView(hostCtx).apply {
            text = subtitleLabel
            setTextColor(Color.parseColor("#9CA3AF"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            gravity = Gravity.CENTER
        }
        statsBox.addView(subView, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            topMargin = blockDp(hostCtx, 4f)
        })

        card.addView(statsBox, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            topMargin = blockDp(hostCtx, 18f)
        })

        val backButton = TextView(hostCtx).apply {
            text = "Go Back (Exit Reels)"
            setTextColor(Color.parseColor("#09090B"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            minHeight = blockDp(hostCtx, 48f)
            background = createBlockBg(
                fillColor = Color.parseColor("#FAFAFA"),
                strokeColor = null,
                radiusPx = blockDp(hostCtx, 14f).toFloat(),
                strokeWidthPx = 0
            )
            setOnClickListener { handleReelsBlockBackAction(appCtx) }
        }
        card.addView(backButton, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            topMargin = blockDp(hostCtx, 20f)
        })

        val openAreteButton = TextView(hostCtx).apply {
            text = "Open Areté Reels Guard"
            setTextColor(Color.parseColor("#E4E4E7"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            minHeight = blockDp(hostCtx, 46f)
            background = createBlockBg(
                fillColor = Color.parseColor("#23232D"),
                strokeColor = Color.parseColor("#353542"),
                radiusPx = blockDp(hostCtx, 14f).toFloat(),
                strokeWidthPx = blockDp(hostCtx, 1f)
            )
            setOnClickListener { openAreteReelsGuard(appCtx) }
        }
        card.addView(openAreteButton, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            topMargin = blockDp(hostCtx, 10f)
        })

        root.addView(card, FrameLayout.LayoutParams(
            maxCardWidth,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            if (customRoot != null) (Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL) else Gravity.CENTER
        ).apply {
            if (customRoot != null) {
                bottomMargin = blockDp(hostCtx, 28f)
            }
        })

        try {
            wm.addView(root, layoutParams)
            blockedOverlayWindowManager = wm
            reelsBlockedOverlayView = root
            reelsBlockedOverlayCountView = countView
            reelsBlockedOverlaySubtitleView = subView
            root.requestFocus()
            Log.i(TAG, "Attached Reels hard-block overlay ($countLabel)")
        } catch (t: Throwable) {
            (root as? CustomBlockingMediaManager.CustomMediaRootLayout)?.releaseMedia()
            Log.w(TAG, "Failed attaching Reels hard-block overlay: ${t.message}")
        }
    }

    /** Dismisses the hard-block overlay safely from any thread. */
    fun dismissReelsBlockedOverlay() {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            dismissReelsBlockedOverlayImmediate()
        } else {
            handler.post { dismissReelsBlockedOverlayImmediate() }
        }
    }

    private fun dismissReelsBlockedOverlayImmediate() {
        val view = reelsBlockedOverlayView
        (view as? CustomBlockingMediaManager.CustomMediaRootLayout)?.releaseMedia()
        val wm = blockedOverlayWindowManager
        reelsBlockedOverlayView = null
        reelsBlockedOverlayCountView = null
        reelsBlockedOverlaySubtitleView = null
        blockedOverlayWindowManager = null
        if (view != null && wm != null) {
            try {
                if (view.isAttachedToWindow) {
                    wm.removeViewImmediate(view)
                } else {
                    wm.removeView(view)
                }
            } catch (_: Throwable) {
            }
        }
    }

    private fun handleReelsBlockBackAction(appCtx: Context) {
        reelsBlockBackGraceUntilElapsed = SystemClock.elapsedRealtime() + REELS_BLOCK_BACK_GRACE_MS
        dismissReelsBlockedOverlayImmediate()
        val service = FocusShieldAccessibilityService.instance ?: (serviceContext as? AccessibilityService)
        service?.performGlobalAction(AccessibilityService.GLOBAL_ACTION_BACK)
        schedulePostBackVerify(appCtx)
    }

    private fun openAreteReelsGuard(appCtx: Context) {
        cancelPostBackVerify()
        reelsBlockBackGraceUntilElapsed = 0L
        dismissReelsBlockedOverlayImmediate()
        try {
            val intent = Intent(appCtx, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            }
            appCtx.startActivity(intent)
        } catch (t: Throwable) {
            Log.w(TAG, "Failed opening Areté from Reels block: ${t.message}")
        }
    }

    private fun schedulePostBackVerify(appCtx: Context) {
        cancelPostBackVerify()
        val check = Runnable {
            postBackVerifyRunnable = null
            if (isReelsBlockingActive(appCtx)) {
                probeActiveWindowNow(appCtx, bypassActiveCheck = true)
            }
        }
        postBackVerifyRunnable = check
        handler.postDelayed(check, REELS_BLOCK_BACK_GRACE_MS + 35L)
    }

    private fun cancelPostBackVerify() {
        postBackVerifyRunnable?.let(handler::removeCallbacks)
        postBackVerifyRunnable = null
    }

    private fun blockDp(context: Context, dp: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, dp, context.resources.displayMetrics).toInt()

    private fun createBlockBg(
        fillColor: Int,
        strokeColor: Int?,
        radiusPx: Float,
        strokeWidthPx: Int
    ): GradientDrawable = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = radiusPx
        setColor(fillColor)
        if (strokeColor != null && strokeWidthPx > 0) {
            setStroke(strokeWidthPx, strokeColor)
        }
    }

    private fun readDailyCounts(prefs: SharedPreferences): MutableMap<String, Int> {
        val result = readDailyIntMap(prefs, KEY_DAILY_COUNTS)
        if (result.isEmpty()) {
            val oldDate = prefs.getString("reels_watched_date", null)
            val oldCount = prefs.getInt("reels_watched_count", 0)
            if (!oldDate.isNullOrBlank() && oldCount > 0) {
                result[oldDate] = oldCount
            }
        }
        return result
    }

    private fun readDailyIntMap(prefs: SharedPreferences, prefKey: String): MutableMap<String, Int> {
        val result = mutableMapOf<String, Int>()
        val stored = prefs.getString(prefKey, null) ?: return result
        try {
            val json = JSONObject(stored)
            val keys = json.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                result[key] = json.optInt(key, 0).coerceAtLeast(0)
            }
        } catch (_: Exception) {
        }
        return result
    }

    private fun pruneOldDays(map: MutableMap<String, Int>) {
        if (map.size > 400) {
            map.keys.sorted().take(map.size - 400).forEach(map::remove)
        }
    }

    private fun todayKey(): String = SimpleDateFormat("yyyy-MM-dd", Locale.ROOT).format(Date())

    private fun yesterdayKey(): String {
        val cal = Calendar.getInstance()
        cal.add(Calendar.DAY_OF_YEAR, -1)
        return SimpleDateFormat("yyyy-MM-dd", Locale.ROOT).format(cal.time)
    }

    private fun formatShortDuration(seconds: Int): String {
        if (seconds <= 0) return "0s"
        val h = seconds / 3600
        val m = (seconds % 3600) / 60
        val s = seconds % 60
        return when {
            h > 0 -> "${h}h ${m}m"
            m > 0 -> "${m}m ${s}s"
            else -> "${s}s"
        }
    }

    private data class BrainStageStyle(
        val stageIndex: Int, // 0=Fresh, 1=Slightly Tired, 2=Wilted, 3=Distressed
        val stateTitle: String,
        val stateMeaning: String,
        val bgColor: Int,
        val strokeColor: Int,
        val accentColor: Int
    )

    private fun resolveBrainStage(count: Int): BrainStageStyle {
        return when {
            count <= THRESHOLD_FRESH_MAX -> BrainStageStyle(
                stageIndex = 0,
                stateTitle = "Fresh",
                stateMeaning = if (count >= 20) "Approaching fatigue" else "Mind sharp",
                bgColor = 0xF4101A17.toInt(),
                strokeColor = 0xE634D399.toInt(),
                accentColor = 0xFF4ADE80.toInt()
            )
            count <= THRESHOLD_SLIGHTLY_TIRED_MAX -> BrainStageStyle(
                stageIndex = 1,
                stateTitle = "Slightly Tired",
                stateMeaning = "Minor fatigue",
                bgColor = 0xF41E1610.toInt(),
                strokeColor = 0xE6FBBF24.toInt(),
                accentColor = 0xFFFBBF24.toInt()
            )
            count <= THRESHOLD_WILTED_MAX -> BrainStageStyle(
                stageIndex = 2,
                stateTitle = "Wilted",
                stateMeaning = "Scroll fatigue",
                bgColor = 0xF4261018.toInt(),
                strokeColor = 0xE6FB7185.toInt(),
                accentColor = 0xFFFB7185.toInt()
            )
            else -> BrainStageStyle(
                stageIndex = 3,
                stateTitle = "Distressed",
                stateMeaning = "Heavy overload",
                bgColor = 0xF51E0D19.toInt(),
                strokeColor = 0xE6EF4444.toInt(),
                accentColor = 0xFFF87171.toInt()
            )
        }
    }

    private fun resolveHealthFraction(count: Int): Float {
        if (count <= 0) return 1.0f
        return when {
            count <= THRESHOLD_FRESH_MAX -> 1.0f - (count / 30f) * 0.25f
            count <= THRESHOLD_SLIGHTLY_TIRED_MAX -> 0.75f - ((count - 30) / 30f) * 0.25f
            count <= THRESHOLD_WILTED_MAX -> 0.50f - ((count - 60) / 40f) * 0.28f
            else -> (0.22f - ((count - 100).coerceIn(0, 60) * 0.0028f)).coerceIn(0.05f, 0.22f)
        }.coerceIn(0.05f, 1.0f)
    }

    private fun showFloatingCounter(context: Context, count: Int, watchSeconds: Int, animatePulse: Boolean) {
        handler.post {
            try {
                // Re-attach cleanly only if actually detached AFTER initial frame attach settles
                val existing = overlayContainer
                if (existing != null && !isOverlayAttachedOrSettling(existing)) {
                    removeFloatingOverlay()
                }

                // CRITICAL: TYPE_ACCESSIBILITY_OVERLAY requires the AccessibilityService context (with a valid window token),
                // NOT ApplicationContext (whose token is null -> BadTokenException)!
                val a11yContext: Context? = FocusShieldAccessibilityService.instance
                    ?: (serviceContext as? AccessibilityService)
                    ?: (context as? AccessibilityService)
                val uiContext: Context = a11yContext ?: appContext ?: context
                val style = resolveBrainStage(count)
                val health = resolveHealthFraction(count)

                if (overlayContainer == null) {
                    val container = LinearLayout(uiContext).apply {
                        orientation = LinearLayout.HORIZONTAL
                        gravity = Gravity.CENTER_VERTICAL
                        setPadding(
                            dpToPx(uiContext, 8f),
                            dpToPx(uiContext, 4f),
                            dpToPx(uiContext, 11f),
                            dpToPx(uiContext, 4f)
                        )
                        background = GradientDrawable().apply {
                            shape = GradientDrawable.RECTANGLE
                            cornerRadius = dpToPx(uiContext, 20f).toFloat()
                            setColor(style.bgColor)
                            setStroke(dpToPx(uiContext, 1.5f), style.strokeColor)
                        }
                        elevation = dpToPx(uiContext, 12f).toFloat()
                        alpha = 1f
                        scaleX = 0.88f
                        scaleY = 0.88f
                    }

                    val avatar = BrainConditionAvatarView(uiContext).apply {
                        layoutParams = LinearLayout.LayoutParams(
                            dpToPx(uiContext, 30f),
                            dpToPx(uiContext, 30f)
                        ).apply {
                            rightMargin = dpToPx(uiContext, 7f)
                        }
                        setStage(style.stageIndex, style.accentColor, count)
                    }

                    val textCol = LinearLayout(uiContext).apply {
                        orientation = LinearLayout.VERTICAL
                        gravity = Gravity.CENTER_VERTICAL
                        layoutParams = LinearLayout.LayoutParams(
                            LinearLayout.LayoutParams.WRAP_CONTENT,
                            LinearLayout.LayoutParams.WRAP_CONTENT
                        )
                    }

                    val reelWord = if (count == 1) "Reel" else "Reels"
                    val titleTv = TextView(uiContext).apply {
                        text = "$count $reelWord • ${style.stateTitle}"
                        textSize = 11.5f
                        typeface = Typeface.DEFAULT_BOLD
                        maxLines = 1
                        ellipsize = TextUtils.TruncateAt.END
                        setTextColor(0xFFFFF8FA.toInt())
                    }

                    val subTv = TextView(uiContext).apply {
                        text = "${style.stateMeaning} • ${formatShortDuration(watchSeconds)}"
                        textSize = 9.5f
                        maxLines = 1
                        ellipsize = TextUtils.TruncateAt.END
                        setTextColor(style.accentColor)
                    }

                    // Fixed compact width prevents WRAP_CONTENT overlay from stretching across the screen!
                    val hpTrack = LinearLayout(uiContext).apply {
                        orientation = LinearLayout.HORIZONTAL
                        weightSum = 1f
                        layoutParams = LinearLayout.LayoutParams(
                            dpToPx(uiContext, 114f),
                            dpToPx(uiContext, 2.5f)
                        ).apply {
                            topMargin = dpToPx(uiContext, 2.5f)
                        }
                        background = GradientDrawable().apply {
                            shape = GradientDrawable.RECTANGLE
                            cornerRadius = dpToPx(uiContext, 2f).toFloat()
                            setColor(0x36FFFFFF)
                        }
                    }
                    val hpFill = View(uiContext).apply {
                        layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.MATCH_PARENT, health)
                        background = GradientDrawable().apply {
                            shape = GradientDrawable.RECTANGLE
                            cornerRadius = dpToPx(uiContext, 2f).toFloat()
                            setColor(style.accentColor)
                        }
                    }
                    hpTrack.addView(hpFill)

                    textCol.addView(titleTv)
                    textCol.addView(subTv)
                    textCol.addView(hpTrack)
                    container.addView(avatar)
                    container.addView(textCol)

                    var attached = false
                    var activeParams: WindowManager.LayoutParams? = null

                    // Primary: Attach via AccessibilityService's valid overlay window token
                    if (a11yContext != null) {
                        val a11yWm = a11yContext.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                        if (a11yWm != null) {
                            val params = buildOverlayLayoutParams(
                                uiContext,
                                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY
                            )
                            try {
                                a11yWm.addView(container, params)
                                windowManager = a11yWm
                                activeParams = params
                                attached = true
                            } catch (t: Throwable) {
                                Log.w(TAG, "TYPE_ACCESSIBILITY_OVERLAY attach failed: ${t.message}")
                            }
                        }
                    }

                    // Fallback: Attach via SYSTEM_ALERT_WINDOW (TYPE_APPLICATION_OVERLAY) if granted
                    val fallbackCtx = appContext ?: uiContext
                    if (!attached && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && Settings.canDrawOverlays(fallbackCtx)) {
                        val appWm = fallbackCtx.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                        if (appWm != null) {
                            val params = buildOverlayLayoutParams(
                                fallbackCtx,
                                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                            )
                            appWm.addView(container, params)
                            windowManager = appWm
                            activeParams = params
                            attached = true
                        }
                    }

                    if (!attached || activeParams == null) {
                        Log.w(TAG, "Unable to attach floating Reel overlay: no valid overlay token/permission.")
                        return@post
                    }

                    attachDragBehavior(uiContext, container, activeParams)
                    overlayAttachPendingUntilElapsed = SystemClock.elapsedRealtime() + 450L
                    overlayContainer = container
                    brainAvatarView = avatar
                    titleTextView = titleTv
                    subtitleTextView = subTv
                    rotFillView = hpFill
                    lastDisplayedCount = count
                    container.animate().alpha(1f).scaleX(1f).scaleY(1f).setDuration(150).start()
                    Log.i(TAG, "Floating Reel overlay visible (draggable): x=${activeParams.x} y=${activeParams.y} count=$count stage=${style.stateTitle}")
                } else {
                    updateOverlayTexts(count, watchSeconds, animatePulse)
                }
            } catch (t: Throwable) {
                Log.w(TAG, "Error showing floating counter: ${t.message}")
                removeFloatingOverlay()
            }
        }
    }

    private fun getStatusBarHeightPx(context: Context): Int {
        val resId = context.resources.getIdentifier("status_bar_height", "dimen", "android")
        if (resId > 0) {
            val h = context.resources.getDimensionPixelSize(resId)
            if (h > 0) return h
        }
        return dpToPx(context, 32f)
    }

    private fun buildOverlayLayoutParams(
        context: Context,
        windowType: Int
    ): WindowManager.LayoutParams {
        val dm = context.resources.displayMetrics
        val screenW = dm.widthPixels.coerceAtLeast(dpToPx(context, 320f))
        val screenH = dm.heightPixels.coerceAtLeast(dpToPx(context, 480f))
        val estimatedWidth = dpToPx(context, 178f)
        val estimatedHeight = dpToPx(context, 44f)
        val sidePad = dpToPx(context, 8f)
        val maxDefaultX = (screenW - estimatedWidth - sidePad).coerceAtLeast(sidePad)
        val safeTopY = (getStatusBarHeightPx(context) + dpToPx(context, 8f))
            .coerceAtLeast(dpToPx(context, 42f))
        val maxY = (screenH - estimatedHeight - dpToPx(context, 24f)).coerceAtLeast(dpToPx(context, 12f))

        val prefsCtx = appContext ?: context
        val prefs = prefsCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val savedX = prefs.getInt(KEY_OVERLAY_X, Int.MIN_VALUE)
        val savedY = prefs.getInt(KEY_OVERLAY_Y, Int.MIN_VALUE)

        val defaultX = ((screenW - estimatedWidth) / 2).coerceIn(sidePad, maxDefaultX)
        val initialX = if (savedX != Int.MIN_VALUE) savedX.coerceIn(sidePad, maxDefaultX) else defaultX
        val initialY = if (savedY != Int.MIN_VALUE) savedY.coerceIn(dpToPx(context, 8f), maxY) else safeTopY.coerceAtMost(maxY)

        return WindowManager.LayoutParams().apply {
            width = WindowManager.LayoutParams.WRAP_CONTENT
            height = WindowManager.LayoutParams.WRAP_CONTENT
            type = windowType
            // Movable overlay: captures drag touches on the pill itself while passing all outside touches through to Instagram
            flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
            format = PixelFormat.TRANSLUCENT
            gravity = Gravity.TOP or Gravity.START
            x = initialX
            y = initialY
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun attachDragBehavior(
        context: Context,
        container: LinearLayout,
        params: WindowManager.LayoutParams
    ) {
        val touchSlop = ViewConfiguration.get(context).scaledTouchSlop
        val sideMargin = dpToPx(context, 6f)
        val topMargin = dpToPx(context, 6f)
        val bottomMargin = dpToPx(context, 12f)

        var downRawX = 0f
        var downRawY = 0f
        var startParamX = 0
        var startParamY = 0

        container.setOnTouchListener { view, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downRawX = event.rawX
                    downRawY = event.rawY
                    startParamX = params.x
                    startParamY = params.y
                    isOverlayDragging = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downRawX
                    val dy = event.rawY - downRawY
                    if (!isOverlayDragging && (abs(dx) > touchSlop || abs(dy) > touchSlop)) {
                        isOverlayDragging = true
                        view.animate().cancel()
                        view.translationX = 0f
                        view.animate().scaleX(1.05f).scaleY(1.05f).setDuration(80).start()
                    }
                    if (isOverlayDragging) {
                        val dm = context.resources.displayMetrics
                        val viewW = if (view.width > 0) view.width else dpToPx(context, 178f)
                        val viewH = if (view.height > 0) view.height else dpToPx(context, 44f)
                        val maxX = (dm.widthPixels - viewW - sideMargin).coerceAtLeast(sideMargin)
                        val maxY = (dm.heightPixels - viewH - bottomMargin).coerceAtLeast(topMargin)

                        params.x = (startParamX + dx.toInt()).coerceIn(sideMargin, maxX)
                        params.y = (startParamY + dy.toInt()).coerceIn(topMargin, maxY)
                        try {
                            windowManager?.updateViewLayout(view, params)
                        } catch (_: Throwable) {
                        }
                    }
                    true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    if (isOverlayDragging) {
                        isOverlayDragging = false
                        view.animate().scaleX(1f).scaleY(1f).setDuration(90).start()
                        val prefsCtx = appContext ?: context
                        prefsCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                            .putInt(KEY_OVERLAY_X, params.x)
                            .putInt(KEY_OVERLAY_Y, params.y)
                            .apply()
                    }
                    true
                }
                else -> false
            }
        }
    }

    private fun updateOverlayTexts(count: Int, watchSeconds: Int, animatePulse: Boolean) {
        handler.post {
            val container = overlayContainer
            if (!isOverlayAttachedOrSettling(container)) {
                val ctx = appContext ?: serviceContext
                removeFloatingOverlay()
                if (ctx != null && reelsScreenActive) {
                    showFloatingCounter(ctx, count, watchSeconds, animatePulse)
                }
                return@post
            }
            val safeContainer = container!!

            val ctx = appContext ?: safeContainer.context
            val style = resolveBrainStage(count)
            val health = resolveHealthFraction(count)
            val reelWord = if (count == 1) "Reel" else "Reels"

            safeContainer.visibility = View.VISIBLE
            safeContainer.alpha = 1f
            titleTextView?.text = "$count $reelWord • ${style.stateTitle}"
            subtitleTextView?.text = "${style.stateMeaning} • ${formatShortDuration(watchSeconds)}"
            subtitleTextView?.setTextColor(style.accentColor)
            brainAvatarView?.setStage(style.stageIndex, style.accentColor, count)

            rotFillView?.let { fill ->
                (fill.layoutParams as? LinearLayout.LayoutParams)?.let { lp ->
                    if (lp.weight != health) {
                        lp.weight = health
                        fill.layoutParams = lp
                    }
                }
                (fill.background as? GradientDrawable)?.setColor(style.accentColor)
            }

            (safeContainer.background as? GradientDrawable)?.apply {
                setColor(style.bgColor)
                setStroke(dpToPx(ctx, 1.5f), style.strokeColor)
            }

            if (animatePulse && count != lastDisplayedCount && !isOverlayDragging) {
                lastDisplayedCount = count
                brainAvatarView?.triggerDamageHit()
                val nudge = dpToPx(ctx, 3f).toFloat()
                safeContainer.animate().cancel()
                safeContainer.alpha = 1f
                safeContainer.animate()
                    .scaleX(1.10f)
                    .scaleY(0.93f)
                    .translationX(-nudge)
                    .setDuration(75)
                    .withEndAction {
                        if (!isOverlayDragging) {
                            safeContainer.animate()
                                .scaleX(1.04f)
                                .scaleY(1.04f)
                                .translationX(nudge)
                                .setDuration(75)
                                .withEndAction {
                                    safeContainer.animate()
                                        .scaleX(1f)
                                        .scaleY(1f)
                                        .translationX(0f)
                                        .setDuration(90)
                                        .start()
                                }
                                .start()
                        }
                    }
                    .start()
            } else if (count != lastDisplayedCount) {
                lastDisplayedCount = count
                brainAvatarView?.triggerDamageHit()
            }
        }
    }

    private fun removeFloatingOverlay() {
        try {
            overlayContainer?.setOnTouchListener(null)
            overlayContainer?.let { windowManager?.removeView(it) }
        } catch (_: Throwable) {
        } finally {
            overlayAttachPendingUntilElapsed = 0L
            isOverlayDragging = false
            overlayContainer = null
            brainAvatarView = null
            titleTextView = null
            subtitleTextView = null
            rotFillView = null
            lastDisplayedCount = -1
        }
    }

    private fun dpToPx(context: Context, dp: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, dp, context.resources.displayMetrics).toInt()

    /**
     * Custom compact kawaii Brain character View with 5 progressive "rotting damage" stages
     * inspired by BrainPal (`Fresh` -> `Sleepy` -> `Tired` -> `Wilted` -> `Brainrot`),
     * plus micro rot hit flash whenever a Reel is watched.
     */
    private class BrainConditionAvatarView(context: Context) : View(context) {
        private var stage: Int = 0
        private var reelCount: Int = 0
        private var accentColor: Int = 0xFF4ADE80.toInt()
        private var damageFlashAlpha: Float = 0f

        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        private val rect = RectF()
        private val decorPath = Path()

        private val damageDecayRunnable = object : Runnable {
            override fun run() {
                if (damageFlashAlpha <= 0.04f) {
                    damageFlashAlpha = 0f
                    invalidate()
                } else {
                    damageFlashAlpha *= 0.72f
                    invalidate()
                    postDelayed(this, 32L)
                }
            }
        }

        fun setStage(newStage: Int, newAccent: Int, count: Int) {
            if (stage != newStage || accentColor != newAccent || reelCount != count) {
                stage = newStage
                accentColor = newAccent
                reelCount = count
                invalidate()
            }
        }

        fun triggerDamageHit() {
            removeCallbacks(damageDecayRunnable)
            damageFlashAlpha = 0.85f
            invalidate()
            postDelayed(damageDecayRunnable, 36L)
        }

        override fun onDetachedFromWindow() {
            removeCallbacks(damageDecayRunnable)
            super.onDetachedFromWindow()
        }

        private fun drawBrainCloud(
            canvas: Canvas,
            cx: Float,
            bcy: Float,
            u: Float,
            squishX: Float,
            squishY: Float,
            puff: Float,
            color: Int
        ) {
            paint.style = Paint.Style.FILL
            paint.color = color
            canvas.drawCircle(cx - 0.30f * u * squishX, bcy + 0.16f * u * squishY, 0.34f * u + puff, paint)
            canvas.drawCircle(cx + 0.30f * u * squishX, bcy + 0.16f * u * squishY, 0.34f * u + puff, paint)
            canvas.drawCircle(cx - 0.48f * u * squishX, bcy - 0.04f * u * squishY, 0.31f * u + puff, paint)
            canvas.drawCircle(cx + 0.48f * u * squishX, bcy - 0.04f * u * squishY, 0.31f * u + puff, paint)
            canvas.drawCircle(cx - 0.34f * u * squishX, bcy - 0.34f * u * squishY, 0.30f * u + puff, paint)
            canvas.drawCircle(cx + 0.34f * u * squishX, bcy - 0.34f * u * squishY, 0.30f * u + puff, paint)
            canvas.drawCircle(cx - 0.13f * u * squishX, bcy - 0.44f * u * squishY, 0.25f * u + puff, paint)
            canvas.drawCircle(cx + 0.13f * u * squishX, bcy - 0.44f * u * squishY, 0.25f * u + puff, paint)
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val w = width.toFloat()
            val h = height.toFloat()
            if (w <= 0f || h <= 0f) return

            val damage = when {
                reelCount <= 0 -> 0f
                reelCount <= 30 -> (reelCount / 30f) * 0.25f
                reelCount <= 60 -> 0.25f + ((reelCount - 30) / 30f) * 0.27f
                reelCount <= 100 -> 0.52f + ((reelCount - 60) / 40f) * 0.28f
                else -> 0.80f + ((reelCount - 100).coerceIn(0, 50) / 50f) * 0.20f
            }.coerceIn(0f, 1f)

            val cx = w * 0.5f
            val cy = h * 0.51f
            val r = min(w, h) * 0.45f
            val u = r * 0.92f
            val droopY = h * 0.044f * damage
            val squishX = 1f + 0.045f * damage
            val squishY = 1f - 0.06f * damage

            // 1. Soft halo + damage pulse ring
            paint.style = Paint.Style.FILL
            paint.color = (accentColor and 0x00FFFFFF) or 0x36000000
            canvas.drawCircle(cx, cy, r * 1.05f, paint)
            if (damageFlashAlpha > 0.02f) {
                paint.color = Color.argb((damageFlashAlpha * 130).toInt().coerceIn(0, 140), 239, 68, 68)
                canvas.drawCircle(cx, cy, r * 1.08f, paint)
            }

            // 2. Continuous rotting brain colors
            val brainFill = when {
                damage < 0.25f -> lerpColor(Color.parseColor("#FF8FAB"), Color.parseColor("#F59E9A"), damage / 0.25f)
                damage < 0.52f -> lerpColor(Color.parseColor("#F59E9A"), Color.parseColor("#D49C88"), (damage - 0.25f) / 0.27f)
                damage < 0.80f -> lerpColor(Color.parseColor("#D49C88"), Color.parseColor("#AC909E"), (damage - 0.52f) / 0.28f)
                else -> lerpColor(Color.parseColor("#AC909E"), Color.parseColor("#8CA382"), (damage - 0.80f) / 0.20f)
            }
            val outlineColor = when (stage) {
                0 -> Color.parseColor("#592335")
                1, 2 -> Color.parseColor("#47303C")
                else -> Color.parseColor("#32202A")
            }

            // 3. Cute scalloped fluffy brain cloud body (outline pass + fill pass)
            drawBrainCloud(canvas, cx, cy + droopY, u, squishX, squishY, w * 0.036f, outlineColor)
            drawBrainCloud(canvas, cx, cy + droopY, u, squishX, squishY, 0f, brainFill)

            // Cute top highlight shimmer in Fresh stage (fades as reels approach 30)
            if (damage < 0.28f) {
                paint.style = Paint.Style.FILL
                paint.color = Color.argb(((1f - damage / 0.28f) * 95).toInt().coerceIn(0, 95), 255, 255, 255)
                rect.set(cx - 0.42f * u, cy - 0.56f * u, cx - 0.12f * u, cy - 0.36f * u)
                canvas.drawOval(rect, paint)
            }

            // Center cortex fold + subtle left/right gyrus curls
            strokePaint.color = Color.argb(95, 70, 22, 42)
            strokePaint.strokeWidth = w * 0.038f
            canvas.drawLine(cx, cy - 0.54f * u + droopY, cx, cy - 0.22f * u + droopY, strokePaint)
            rect.set(cx - 0.44f * u, cy - 0.38f * u + droopY, cx - 0.16f * u, cy - 0.18f * u + droopY)
            canvas.drawArc(rect, 190f, 130f, false, strokePaint)
            rect.set(cx + 0.16f * u, cy - 0.38f * u + droopY, cx + 0.44f * u, cy - 0.18f * u + droopY)
            canvas.drawArc(rect, 220f, 130f, false, strokePaint)

            // 4. Progressive rot spots / bruises & cracks (continuous from reel 20+)
            if (damage >= 0.30f) {
                paint.style = Paint.Style.FILL
                val bruiseAlpha = (((damage - 0.30f) / 0.70f) * 130f).toInt().coerceIn(20, 135)
                paint.color = if (stage >= 3) Color.argb(bruiseAlpha, 110, 128, 74) else Color.argb(bruiseAlpha, 126, 78, 108)
                canvas.drawCircle(cx + 0.40f * u, cy + 0.14f * u + droopY, w * 0.075f, paint)
                if (damage >= 0.55f) {
                    canvas.drawCircle(cx - 0.42f * u, cy + 0.12f * u + droopY, w * 0.068f, paint)
                }
            }

            if (damage >= 0.22f) {
                val crackT = ((damage - 0.22f) / 0.78f).coerceIn(0f, 1f)
                strokePaint.color = outlineColor
                strokePaint.strokeWidth = w * (0.024f + 0.012f * crackT)
                decorPath.reset()
                decorPath.moveTo(cx + 0.26f * u, cy - 0.52f * u + droopY)
                decorPath.lineTo(cx + 0.20f * u, cy - 0.36f * u + droopY)
                if (crackT > 0.35f) {
                    decorPath.lineTo(cx + 0.28f * u, cy - 0.25f * u + droopY)
                }
                canvas.drawPath(decorPath, strokePaint)
                if (damage >= 0.60f) {
                    decorPath.reset()
                    decorPath.moveTo(cx - 0.32f * u, cy - 0.44f * u + droopY)
                    decorPath.lineTo(cx - 0.22f * u, cy - 0.28f * u + droopY)
                    decorPath.lineTo(cx - 0.30f * u, cy - 0.14f * u + droopY)
                    canvas.drawPath(decorPath, strokePaint)
                }
            }
            if (stage >= 2) {
                canvas.save()
                canvas.rotate(-22f, cx - 0.26f * u, cy - 0.34f * u + droopY)
                paint.style = Paint.Style.FILL
                paint.color = Color.parseColor("#FDE68A")
                rect.set(
                    cx - 0.43f * u,
                    cy - 0.41f * u + droopY,
                    cx - 0.09f * u,
                    cy - 0.27f * u + droopY
                )
                canvas.drawRoundRect(rect, w * 0.04f, w * 0.04f, paint)
                strokePaint.color = Color.parseColor("#92400E")
                strokePaint.strokeWidth = w * 0.022f
                canvas.drawRoundRect(rect, w * 0.04f, w * 0.04f, strokePaint)
                canvas.restore()
            }
            if (stage >= 3) {
                paint.style = Paint.Style.FILL
                paint.color = Color.parseColor("#84CC16")
                rect.set(cx + 0.22f * u, cy + 0.32f * u + droopY, cx + 0.34f * u, cy + 0.62f * u + droopY)
                canvas.drawRoundRect(rect, w * 0.06f, w * 0.06f, paint)
            }

            // 5. Cheeks / Under-eye bags
            val leftEyeX = cx - 0.26f * u
            val rightEyeX = cx + 0.26f * u
            val eyeY = cy - 0.04f * u + droopY

            if (stage <= 1) {
                paint.style = Paint.Style.FILL
                paint.color = Color.argb((120 * (1f - damage)).toInt().coerceIn(30, 120), 251, 111, 146)
                rect.set(leftEyeX - w * 0.10f, eyeY + w * 0.06f, leftEyeX + w * 0.05f, eyeY + w * 0.13f)
                canvas.drawOval(rect, paint)
                rect.set(rightEyeX - w * 0.05f, eyeY + w * 0.06f, rightEyeX + w * 0.10f, eyeY + w * 0.13f)
                canvas.drawOval(rect, paint)
            } else {
                strokePaint.color = Color.argb(150, 91, 46, 86)
                strokePaint.strokeWidth = w * 0.032f
                rect.set(leftEyeX - w * 0.09f, eyeY + w * 0.03f, leftEyeX + w * 0.09f, eyeY + w * 0.12f)
                canvas.drawArc(rect, 15f, 150f, false, strokePaint)
                rect.set(rightEyeX - w * 0.09f, eyeY + w * 0.03f, rightEyeX + w * 0.09f, eyeY + w * 0.12f)
                canvas.drawArc(rect, 15f, 150f, false, strokePaint)
            }

            // 6. Kawaii Eyes & Mouth per stage (0=Fresh, 1=Slightly Tired, 2=Wilted, 3=Distressed)
            val ink = Color.parseColor("#1D0E18")
            when (stage) {
                0 -> {
                    paint.style = Paint.Style.FILL
                    paint.color = ink
                    val er = w * 0.072f
                    canvas.drawCircle(leftEyeX, eyeY, er, paint)
                    canvas.drawCircle(rightEyeX, eyeY, er, paint)
                    paint.color = Color.WHITE
                    canvas.drawCircle(leftEyeX - er * 0.30f, eyeY - er * 0.30f, er * 0.36f, paint)
                    canvas.drawCircle(rightEyeX - er * 0.30f, eyeY - er * 0.30f, er * 0.36f, paint)

                    strokePaint.color = ink
                    strokePaint.strokeWidth = w * 0.045f
                    rect.set(cx - 0.14f * u, eyeY + 0.05f * u, cx + 0.14f * u, eyeY + 0.24f * u)
                    canvas.drawArc(rect, 15f, 150f, false, strokePaint)

                    paint.color = Color.parseColor("#FEF08A")
                    canvas.drawCircle(cx + 0.58f * u, cy - 0.44f * u, w * 0.036f, paint)
                }
                1 -> {
                    paint.style = Paint.Style.FILL
                    paint.color = ink
                    val er = w * 0.065f
                    canvas.drawCircle(leftEyeX, eyeY + w * 0.01f, er, paint)
                    canvas.drawCircle(rightEyeX, eyeY + w * 0.01f, er, paint)
                    paint.color = brainFill
                    rect.set(leftEyeX - er * 1.2f, eyeY - er * 1.1f, leftEyeX + er * 1.2f, eyeY + w * 0.015f)
                    canvas.drawRect(rect, paint)
                    rect.set(rightEyeX - er * 1.2f, eyeY - er * 1.1f, rightEyeX + er * 1.2f, eyeY + w * 0.015f)
                    canvas.drawRect(rect, paint)
                    strokePaint.color = ink
                    strokePaint.strokeWidth = w * 0.040f
                    canvas.drawLine(leftEyeX - er * 1.1f, eyeY + w * 0.01f, leftEyeX + er * 1.1f, eyeY + w * 0.01f, strokePaint)
                    canvas.drawLine(rightEyeX - er * 1.1f, eyeY + w * 0.01f, rightEyeX + er * 1.1f, eyeY + w * 0.01f, strokePaint)

                    canvas.drawLine(cx - 0.11f * u, eyeY + 0.18f * u, cx + 0.11f * u, eyeY + 0.18f * u, strokePaint)
                    paint.color = Color.parseColor("#60A5FA")
                    canvas.drawCircle(cx + 0.56f * u, cy - 0.24f * u, w * 0.042f, paint)
                }
                2 -> {
                    strokePaint.color = ink
                    strokePaint.strokeWidth = w * 0.044f
                    val d = w * 0.060f
                    decorPath.reset()
                    decorPath.moveTo(leftEyeX - d, eyeY - d * 0.8f)
                    decorPath.lineTo(leftEyeX + d * 0.6f, eyeY)
                    decorPath.lineTo(leftEyeX - d, eyeY + d * 0.8f)
                    decorPath.moveTo(rightEyeX + d, eyeY - d * 0.8f)
                    decorPath.lineTo(rightEyeX - d * 0.6f, eyeY)
                    decorPath.lineTo(rightEyeX + d, eyeY + d * 0.8f)
                    canvas.drawPath(decorPath, strokePaint)

                    rect.set(cx - 0.16f * u, eyeY + 0.14f * u, cx + 0.16f * u, eyeY + 0.32f * u)
                    canvas.drawArc(rect, 195f, 150f, false, strokePaint)
                }
                else -> {
                    strokePaint.color = ink
                    strokePaint.strokeWidth = w * 0.046f
                    val d = w * 0.060f
                    canvas.drawLine(leftEyeX - d, eyeY - d, leftEyeX + d, eyeY + d, strokePaint)
                    canvas.drawLine(leftEyeX + d, eyeY - d, leftEyeX - d, eyeY + d, strokePaint)
                    canvas.drawLine(rightEyeX - d, eyeY - d, rightEyeX + d, eyeY + d, strokePaint)
                    canvas.drawLine(rightEyeX + d, eyeY - d, rightEyeX - d, eyeY + d, strokePaint)

                    decorPath.reset()
                    val my = eyeY + 0.21f * u
                    decorPath.moveTo(cx - 0.18f * u, my + 0.03f * u)
                    decorPath.lineTo(cx - 0.06f * u, my - 0.04f * u)
                    decorPath.lineTo(cx + 0.06f * u, my + 0.04f * u)
                    decorPath.lineTo(cx + 0.18f * u, my - 0.03f * u)
                    canvas.drawPath(decorPath, strokePaint)
                }
            }
        }

        private fun lerpColor(startColor: Int, endColor: Int, fraction: Float): Int {
            val t = fraction.coerceIn(0f, 1f)
            val a = Color.alpha(startColor) + ((Color.alpha(endColor) - Color.alpha(startColor)) * t).toInt()
            val r = Color.red(startColor) + ((Color.red(endColor) - Color.red(startColor)) * t).toInt()
            val g = Color.green(startColor) + ((Color.green(endColor) - Color.green(startColor)) * t).toInt()
            val b = Color.blue(startColor) + ((Color.blue(endColor) - Color.blue(startColor)) * t).toInt()
            return Color.argb(a, r, g, b)
        }
    }
}
