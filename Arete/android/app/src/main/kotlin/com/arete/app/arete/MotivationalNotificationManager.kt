package com.arete.app.arete

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationManagerCompat
import kotlin.random.Random

/**
 * Shared smart motivational notification library and 60-120 minute randomized scheduler.
 * Uses ONE shared mixed collection for every user with anti-repeat & category rotation logic,
 * survives app kills/reboots via AlarmManager + SharedPreferences, and strictly suppresses itself
 * whenever Ultra Focus Mode is actively RUNNING.
 */
object MotivationalNotificationManager {
    private const val TAG = "MotivationManager"
    private const val PREF_NAME = "arete_motivation_prefs"
    private const val KEY_ENABLED = "motivation_enabled"
    private const val KEY_NEXT_TRIGGER_MS = "next_trigger_ms"
    private const val KEY_RECENT_IDS = "recent_ids_csv"
    private const val KEY_LAST_CATEGORY = "last_category"
    private const val KEY_LAST_DELIVERED_AT_MS = "last_delivered_at_ms"
    private const val KEY_LAST_MESSAGE_ID = "last_message_id"
    private const val KEY_SUPPRESSED_BY_ULTRA = "suppressed_by_ultra"

    private const val ALARM_REQ_CODE = 9120
    private const val MIN_INTERVAL_MS = 30L * 60_000L // 30 minutes
    private const val MAX_INTERVAL_MS = 45L * 60_000L // 45 minutes
    private const val INITIAL_WELCOME_DELAY_MS = 5_000L
    private const val RECENT_HISTORY_LIMIT = 24

    @Volatile
    private var lastOverdueCheckAtMs: Long = 0L

    enum class Category(val id: String, val label: String) {
        FUTURE_TOGETHER("future_together", "Shared Future & Growth"),
        ACADEMIC_CGPA("academic_cgpa", "Academic & CGPA"),
        CODING_CAREER("coding_career", "Coding & Career"),
        DISCIPLINE("discipline", "Discipline & Focus"),
        CHARACTER_INSPIRED("character_inspired", "Mindset Mentors")
    }

    data class MotivationalEntry(
        val id: String,
        val category: Category,
        val notificationTitle: String,
        val shortText: String,
        val extendedNote: String,
        val inspirationTag: String? = null
    )

    val SHARED_MESSAGES: List<MotivationalEntry> = listOf(
        // --- Future Together & Marriage (Mature, loving, shared ambitions — zero pressure) ---
        MotivationalEntry(
            id = "ft_1",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "One day, you want to marry each other. Build a future you both can be proud of.",
            extendedNote = "Every focused session today builds stability, confidence, and freedom for the life you and Ashu want to share tomorrow."
        ),
        MotivationalEntry(
            id = "ft_2",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "Keep Building Your Future",
            shortText = "Work hard today for the life you both dream of tomorrow.",
            extendedNote = "Big shared milestones are built quietly from daily discipline, finished study goals, and steady progress on your careers."
        ),
        MotivationalEntry(
            id = "ft_3",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Your future deserves two people who never stop growing.",
            extendedNote = "Investing in your knowledge, character, and craft today makes tomorrow's partnership stronger on both sides."
        ),
        MotivationalEntry(
            id = "ft_4",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "Your Daily Motivation",
            shortText = "You both have dreams to fulfil. Make today's efforts count.",
            extendedNote = "Protect an hour for what truly moves the needle. When both of you stay committed to growth, every shared dream gets closer."
        ),
        MotivationalEntry(
            id = "ft_5",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Someday, look back and feel proud of everything you built together.",
            extendedNote = "Years from now, the nights you studied, coded, and stayed consistent will become the foundation of the life you wanted."
        ),
        MotivationalEntry(
            id = "ft_6",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "Keep Building Your Future",
            shortText = "Build your careers, fulfil your ambitions, and make that future together possible.",
            extendedNote = "Career independence and personal mastery give your shared plans real wings. Show up for today's work with intention."
        ),
        MotivationalEntry(
            id = "ft_7",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Your dreams include a future together. Give those dreams your best efforts.",
            extendedNote = "Ashu and your future deserve your focus over empty scrolling. Turn distractions down and put real work on the table."
        ),
        MotivationalEntry(
            id = "ft_8",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "Keep Building Your Future",
            shortText = "Study today. Build your future. Celebrate how far you've come together.",
            extendedNote = "Small focused blocks stack up faster than you expect. Keep building one lecture, one project, and one good day at a time."
        ),
        MotivationalEntry(
            id = "ft_9",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "Your Daily Motivation",
            shortText = "A beautiful future needs effort from both sides. Keep growing.",
            extendedNote = "Mutual respect shines brightest when both partners stay dedicated to learning, discipline, and becoming their best selves."
        ),
        MotivationalEntry(
            id = "ft_10",
            category = Category.FUTURE_TOGETHER,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Ashu and your shared dream deserves today's calm focus and honest work.",
            extendedNote = "Let the dream of building a joyful life and marrying each other remind you why your goals are worth real daily effort."
        ),

        // --- Academic Success & CGPA ---
        MotivationalEntry(
            id = "ac_1",
            category = Category.ACADEMIC_CGPA,
            notificationTitle = "Your Daily Motivation",
            shortText = "This semester deserves your best CGPA. Start working for it today.",
            extendedNote = "Top semester results are decided in ordinary weekday study blocks long before final exams arrive."
        ),
        MotivationalEntry(
            id = "ac_2",
            category = Category.ACADEMIC_CGPA,
            notificationTitle = "Academic Goal Check-In",
            shortText = "Your next result can reflect the effort you put in today.",
            extendedNote = "Close the gap between knowing what matters and finishing one topic properly right now."
        ),
        MotivationalEntry(
            id = "ac_3",
            category = Category.ACADEMIC_CGPA,
            notificationTitle = "Your Daily Motivation",
            shortText = "One lecture, one assignment, one revision at a time.",
            extendedNote = "You do not have to finish the whole semester tonight. Just finish the single concept or assignment in front of you."
        ),
        MotivationalEntry(
            id = "ac_4",
            category = Category.ACADEMIC_CGPA,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Don't wait for exam season. Build your CGPA every day.",
            extendedNote = "Daily revisions compound quietly so your current CGPA rises and upcoming semesters feel much calmer and stronger."
        ),
        MotivationalEntry(
            id = "ac_5",
            category = Category.ACADEMIC_CGPA,
            notificationTitle = "Keep Building Your Future",
            shortText = "Your upcoming semesters can be even better. Start building strong foundations now.",
            extendedNote = "Deep understanding this semester reduces friction in every advanced course and interview that follows."
        ),
        MotivationalEntry(
            id = "ac_6",
            category = Category.ACADEMIC_CGPA,
            notificationTitle = "Your Daily Motivation",
            shortText = "Imagine opening your result and feeling genuinely proud.",
            extendedNote = "That quiet feeling of earning a high CGPA through honest daily preparation starts with the next 30 minutes."
        ),
        MotivationalEntry(
            id = "ac_7",
            category = Category.ACADEMIC_CGPA,
            notificationTitle = "Academic Goal Check-In",
            shortText = "Your CGPA is built through consistent efforts, not last-minute miracles.",
            extendedNote = "Trade cramming stress later for steady, calm mastery today."
        ),
        MotivationalEntry(
            id = "ac_8",
            category = Category.ACADEMIC_CGPA,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Make this semester a turning point.",
            extendedNote = "Set a clear academic standard for yourself this term and back it with focused hours."
        ),
        MotivationalEntry(
            id = "ac_9",
            category = Category.ACADEMIC_CGPA,
            notificationTitle = "Your Daily Motivation",
            shortText = "Future you will thank you for studying today.",
            extendedNote = "Every page of real comprehension today buys peace of mind for exams, internships, and upcoming semesters."
        ),

        // --- Coding, Technology & Career ---
        MotivationalEntry(
            id = "cc_1",
            category = Category.CODING_CAREER,
            notificationTitle = "Builder Mindset",
            shortText = "Think like Tony Stark. Don't just use technology. Build it.",
            extendedNote = "Move from passive consumer to AI-native engineer: sketch the system, write the code, debug until it works.",
            inspirationTag = "Tony Stark Inspired"
        ),
        MotivationalEntry(
            id = "cc_2",
            category = Category.CODING_CAREER,
            notificationTitle = "Builder Mindset",
            shortText = "Your ideas deserve execution. Start creating.",
            extendedNote = "A working prototype beats a hundred rough notes. Open your editor and push one real feature forward today."
        ),
        MotivationalEntry(
            id = "cc_3",
            category = Category.CODING_CAREER,
            notificationTitle = "Your Daily Motivation",
            shortText = "Every coding problem you solve makes you a stronger developer.",
            extendedNote = "Struggling cleanly with a tough bug or algorithm is literally how engineering intuition gets forged."
        ),
        MotivationalEntry(
            id = "cc_4",
            category = Category.CODING_CAREER,
            notificationTitle = "Keep Building Your Future",
            shortText = "Your future engineering career is being built one line of code at a time.",
            extendedNote = "Consistent problem solving, architecture practice, and clean shipping separate confident engineers from the crowd."
        ),
        MotivationalEntry(
            id = "cc_5",
            category = Category.CODING_CAREER,
            notificationTitle = "Builder Mindset",
            shortText = "Stop memorizing solutions. Start understanding problems.",
            extendedNote = "When you understand first principles and data flow cleanly, unfamiliar interview questions stop feeling scary."
        ),
        MotivationalEntry(
            id = "cc_6",
            category = Category.CODING_CAREER,
            notificationTitle = "Your Daily Motivation",
            shortText = "Consistency in coding creates confidence in interviews.",
            extendedNote = "One focused coding session every day builds fluency faster than sporadic marathon weekends."
        ),
        MotivationalEntry(
            id = "cc_7",
            category = Category.CODING_CAREER,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Build skills that your future self will be proud of.",
            extendedNote = "Invest time in AI-native tooling, core engineering, and independent debugging — skills nobody can take away."
        ),
        MotivationalEntry(
            id = "cc_8",
            category = Category.CODING_CAREER,
            notificationTitle = "Builder Mindset",
            shortText = "Don't just consume technology. Understand it, create it, and innovate.",
            extendedNote = "Put down the feed and spend an hour building software that reflects how capable you want to become."
        ),

        // --- Discipline & Self-Improvement ---
        MotivationalEntry(
            id = "ds_1",
            category = Category.DISCIPLINE,
            notificationTitle = "Your Daily Motivation",
            shortText = "You can do it. Start with just the next 30 minutes.",
            extendedNote = "Do not negotiate with overwhelm. Set 30 minutes on the Focus Timer and earn one clean win."
        ),
        MotivationalEntry(
            id = "ds_2",
            category = Category.DISCIPLINE,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Don't waste your time, baby. Your dreams need you.",
            extendedNote = "Gentle wake-up call: your time and energy are too valuable for mindless scrolling. Come back to what matters."
        ),
        MotivationalEntry(
            id = "ds_3",
            category = Category.DISCIPLINE,
            notificationTitle = "Your Daily Motivation",
            shortText = "The motivation you are waiting for might come after you start.",
            extendedNote = "Action creates momentum, and momentum creates confidence. Start small for five minutes and let focus take over."
        ),
        MotivationalEntry(
            id = "ds_4",
            category = Category.DISCIPLINE,
            notificationTitle = "Your Daily Motivation",
            shortText = "You already know what you need to do. Take the first step.",
            extendedNote = "Clarity feels lighter the moment you begin the task you have been putting off."
        ),
        MotivationalEntry(
            id = "ds_5",
            category = Category.DISCIPLINE,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Your potential deserves consistent effort.",
            extendedNote = "Talent sets the ceiling, but daily discipline determines how much of it becomes real."
        ),
        MotivationalEntry(
            id = "ds_6",
            category = Category.DISCIPLINE,
            notificationTitle = "Focus Check-In",
            shortText = "A distracted hour cannot replace a focused hour.",
            extendedNote = "Give your work one uninterrupted block instead of three fragmented hours with your phone nearby."
        ),
        MotivationalEntry(
            id = "ds_7",
            category = Category.DISCIPLINE,
            notificationTitle = "Your Daily Motivation",
            shortText = "You don't need a perfect day. You need a productive next hour.",
            extendedNote = "Even if earlier hours felt slow, the very next hour can rescue the whole day."
        ),
        MotivationalEntry(
            id = "ds_8",
            category = Category.DISCIPLINE,
            notificationTitle = "A Reminder for Your Dreams",
            shortText = "Remember why you started.",
            extendedNote = "Hold onto the future, the self-respect, and the shared dreams that inspired this journey in the first place."
        ),
        MotivationalEntry(
            id = "ds_9",
            category = Category.DISCIPLINE,
            notificationTitle = "Focus Check-In",
            shortText = "Your future is built by what you do when nobody is watching.",
            extendedNote = "Private discipline creates public results. Stay faithful to your standards even in quiet hours."
        ),

        // --- Character Inspired (Original reflections — Tony Stark, Steve Rogers, Thomas Shelby) ---
        MotivationalEntry(
            id = "ch_tony_1",
            category = Category.CHARACTER_INSPIRED,
            notificationTitle = "Builder Mindset",
            shortText = "Think like Tony Stark. Build something extraordinary.",
            extendedNote = "Original inspiration from Tony Stark's inventive drive: sharpen your craft, solve hard technical problems, and ship bold systems.",
            inspirationTag = "Tony Stark • Innovation"
        ),
        MotivationalEntry(
            id = "ch_tony_2",
            category = Category.CHARACTER_INSPIRED,
            notificationTitle = "Builder Mindset",
            shortText = "Genius means nothing without the work behind it.",
            extendedNote = "Original inspiration from Tony Stark: long nights in the lab learning and iterating matter more than raw talk.",
            inspirationTag = "Tony Stark • Craft"
        ),
        MotivationalEntry(
            id = "ch_steve_1",
            category = Category.CHARACTER_INSPIRED,
            notificationTitle = "Your Daily Motivation",
            shortText = "Stay disciplined even when nobody is watching.",
            extendedNote = "Original inspiration from Steve Rogers' steadiness: integrity and steady grit show up long before applause arrives.",
            inspirationTag = "Steve Rogers • Discipline"
        ),
        MotivationalEntry(
            id = "ch_steve_2",
            category = Category.CHARACTER_INSPIRED,
            notificationTitle = "Your Daily Motivation",
            shortText = "Do the right thing, even when it gets difficult.",
            extendedNote = "Original inspiration from Steve Rogers: choose the harder, worthwhile focus block over comfortable procrastination.",
            inspirationTag = "Steve Rogers • Courage"
        ),
        MotivationalEntry(
            id = "ch_steve_3",
            category = Category.CHARACTER_INSPIRED,
            notificationTitle = "Your Daily Motivation",
            shortText = "Never give up just because the journey gets hard.",
            extendedNote = "Original inspiration from Steve Rogers: setbacks do not end your semester or career path — consistency carries you through.",
            inspirationTag = "Steve Rogers • Resilience"
        ),
        MotivationalEntry(
            id = "ch_shelby_1",
            category = Category.CHARACTER_INSPIRED,
            notificationTitle = "Strategic Mindset",
            shortText = "Think ahead. Stay calm. Execute your plan.",
            extendedNote = "Original inspiration from Thomas Shelby's composure: slow your breathing, map the next three steps, and execute cleanly.",
            inspirationTag = "Thomas Shelby • Strategy"
        ),
        MotivationalEntry(
            id = "ch_shelby_2",
            category = Category.CHARACTER_INSPIRED,
            notificationTitle = "Strategic Mindset",
            shortText = "Let your actions speak louder than your intentions.",
            extendedNote = "Original inspiration from Thomas Shelby: skip endless announcements and let finished projects and strong results do the talking.",
            inspirationTag = "Thomas Shelby • Execution"
        ),
        MotivationalEntry(
            id = "ch_shelby_3",
            category = Category.CHARACTER_INSPIRED,
            notificationTitle = "Strategic Mindset",
            shortText = "Plan your moves. Work towards your future.",
            extendedNote = "Original inspiration from Thomas Shelby: every planned hour today strengthens your position for the years ahead.",
            inspirationTag = "Thomas Shelby • Planning"
        )
    )

    private fun getPrefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)

    fun isEnabled(context: Context): Boolean =
        getPrefs(context).getBoolean(KEY_ENABLED, true)

    fun setEnabled(context: Context, enabled: Boolean) {
        getPrefs(context).edit().putBoolean(KEY_ENABLED, enabled).apply()
        if (enabled) {
            if (!FocusShieldPreferences.isUltraFocusLockActive(context)) {
                scheduleNext(context, forceReschedule = true)
            }
        } else {
            cancelScheduled(context)
            AreteNotificationHelper.cancelMotivationalNotification(context)
        }
    }

    /** Ensures a valid future alarm exists; delivers an initial greeting soon after first install. */
    @Synchronized
    fun ensureScheduled(context: Context) {
        val appCtx = context.applicationContext
        if (!isEnabled(appCtx)) return
        if (FocusShieldPreferences.isUltraFocusLockActive(appCtx)) {
            Log.d(TAG, "Ultra Focus active; skipping motivational schedule until released.")
            return
        }
        val prefs = getPrefs(appCtx)
        val now = System.currentTimeMillis()
        val lastDelivered = prefs.getLong(KEY_LAST_DELIVERED_AT_MS, 0L)
        val existingNext = prefs.getLong(KEY_NEXT_TRIGGER_MS, 0L)

        // First-ever activation: fire initial notification shortly so user sees live delivery promptly,
        // then resume normal 60-120 minute randomized cadence from onAlarmTriggered.
        if (lastDelivered == 0L && (existingNext == 0L || existingNext > now + 60_000L)) {
            val welcomeTrigger = now + INITIAL_WELCOME_DELAY_MS
            prefs.edit().putLong(KEY_NEXT_TRIGGER_MS, welcomeTrigger).apply()
            registerAlarm(appCtx, welcomeTrigger)
            Log.i(TAG, "Scheduled initial motivational greeting in ${INITIAL_WELCOME_DELAY_MS / 1000L}s")
            return
        }

        if (existingNext > 0L && existingNext <= now) {
            onAlarmTriggered(appCtx)
            return
        }

        if (existingNext > now && existingNext <= now + MAX_INTERVAL_MS + 60_000L) {
            // Preserve valid existing future trigger across app opens & normal Focus sessions
            registerAlarm(appCtx, existingNext)
            return
        }
        scheduleNext(appCtx, forceReschedule = true)
    }

    fun onBootCompleted(context: Context) {
        val appCtx = context.applicationContext
        if (!isEnabled(appCtx)) return
        if (FocusShieldPreferences.isUltraFocusLockActive(appCtx)) return
        val next = getPrefs(appCtx).getLong(KEY_NEXT_TRIGGER_MS, 0L)
        val now = System.currentTimeMillis()
        if (next <= now) {
            onAlarmTriggered(appCtx)
        } else {
            registerAlarm(appCtx, next)
        }
    }

    /** Background heartbeat safeguard for OEMs that defer idle AlarmManager broadcasts. */
    @Synchronized
    fun deliverIfOverdue(context: Context) {
        val now = System.currentTimeMillis()
        if (now - lastOverdueCheckAtMs < 30_000L) return
        lastOverdueCheckAtMs = now
        val appCtx = context.applicationContext
        if (!isEnabled(appCtx)) return
        if (FocusShieldPreferences.isUltraFocusLockActive(appCtx)) return
        val next = getPrefs(appCtx).getLong(KEY_NEXT_TRIGGER_MS, 0L)
        if (next in 1L..now) {
            onAlarmTriggered(appCtx)
        }
    }

    /** Called immediately when Ultra Focus Mode starts/resumes -> pauses notifications & clears active one. */
    @Synchronized
    fun onUltraFocusStarted(context: Context) {
        val appCtx = context.applicationContext
        getPrefs(appCtx).edit().putBoolean(KEY_SUPPRESSED_BY_ULTRA, true).apply()
        val alarmManager = appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        alarmManager?.cancel(buildAlarmPendingIntent(appCtx))
        AreteNotificationHelper.cancelMotivationalNotification(appCtx)
        Log.i(TAG, "Suppressed motivational notifications during active Ultra Focus session.")
    }

    /** Resumes existing schedule (or catches up shortly) ONLY after an Ultra Focus suppression. */
    @Synchronized
    fun onUltraFocusReleased(context: Context) {
        val appCtx = context.applicationContext
        val prefs = getPrefs(appCtx)
        val wasSuppressed = prefs.getBoolean(KEY_SUPPRESSED_BY_ULTRA, false)
        if (!wasSuppressed) return
        prefs.edit().putBoolean(KEY_SUPPRESSED_BY_ULTRA, false).apply()

        if (!isEnabled(appCtx)) return
        if (FocusShieldPreferences.isUltraFocusLockActive(appCtx)) return

        val now = System.currentTimeMillis()
        val savedNext = prefs.getLong(KEY_NEXT_TRIGGER_MS, 0L)
        if (savedNext in 1L..now) {
            // An interval elapsed during the Ultra session: deliver soon without resetting 2h clock
            val catchUpAt = now + INITIAL_WELCOME_DELAY_MS
            prefs.edit().putLong(KEY_NEXT_TRIGGER_MS, catchUpAt).apply()
            registerAlarm(appCtx, catchUpAt)
            Log.i(TAG, "Resumed motivational catch-up in ${INITIAL_WELCOME_DELAY_MS / 1000L}s after Ultra Focus")
        } else if (savedNext > now) {
            registerAlarm(appCtx, savedNext)
            Log.i(TAG, "Restored preserved motivational schedule after Ultra Focus release")
        } else {
            scheduleNext(appCtx, forceReschedule = true)
        }
    }

    /** Computes a fresh randomized delay strictly within [60, 120] minutes. */
    fun computeRandomizedIntervalMs(random: Random = Random.Default): Long {
        return random.nextLong(MIN_INTERVAL_MS, MAX_INTERVAL_MS + 1L)
    }

    fun scheduleNext(context: Context, forceReschedule: Boolean = false): Long {
        val appCtx = context.applicationContext
        if (!isEnabled(appCtx) || FocusShieldPreferences.isUltraFocusLockActive(appCtx)) {
            cancelScheduled(appCtx)
            return 0L
        }
        val prefs = getPrefs(appCtx)
        val now = System.currentTimeMillis()
        val existing = prefs.getLong(KEY_NEXT_TRIGGER_MS, 0L)
        if (!forceReschedule && existing > now + 30_000L) {
            registerAlarm(appCtx, existing)
            return existing
        }
        val delayMs = computeRandomizedIntervalMs()
        val triggerAtMs = now + delayMs
        prefs.edit().putLong(KEY_NEXT_TRIGGER_MS, triggerAtMs).apply()
        registerAlarm(appCtx, triggerAtMs)
        Log.i(TAG, "Scheduled next motivational notification in ${delayMs / 60000L}m")
        return triggerAtMs
    }

    fun cancelScheduled(context: Context) {
        val appCtx = context.applicationContext
        val alarmManager = appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        alarmManager?.cancel(buildAlarmPendingIntent(appCtx))
        getPrefs(appCtx).edit().remove(KEY_NEXT_TRIGGER_MS).apply()
    }

    @Synchronized
    fun onAlarmTriggered(context: Context) {
        val appCtx = context.applicationContext
        if (!isEnabled(appCtx)) {
            cancelScheduled(appCtx)
            return
        }
        if (FocusShieldPreferences.isUltraFocusLockActive(appCtx)) {
            // Strictly paused during active Ultra Focus; coordinator resumes on release.
            onUltraFocusStarted(appCtx)
            return
        }

        if (canDeliverVisibleNotification(appCtx)) {
            val picked = selectNextMessage(appCtx)
            recordDeliveredMessage(appCtx, picked)
            AreteNotificationHelper.showMotivationalNotification(
                context = appCtx,
                title = picked.notificationTitle,
                message = picked.shortText,
                categoryLabel = picked.category.label
            )
            Log.i(TAG, "Delivered motivational notification id=${picked.id} cat=${picked.category.id}")
        } else {
            Log.i(TAG, "Notification permission or DND blocked delivery; keeping schedule alive.")
        }

        // Always enqueue the next randomized 30-45m slot
        scheduleNext(appCtx, forceReschedule = true)
    }

    /** Instant manual preview used from in-app Settings/Motivation screen (still blocked during active Ultra Focus). */
    fun sendImmediatePreview(context: Context): Boolean {
        val appCtx = context.applicationContext
        if (FocusShieldPreferences.isUltraFocusLockActive(appCtx)) {
            return false
        }
        val picked = selectNextMessage(appCtx)
        recordDeliveredMessage(appCtx, picked)
        AreteNotificationHelper.showMotivationalNotification(
            context = appCtx,
            title = picked.notificationTitle,
            message = picked.shortText,
            categoryLabel = picked.category.label
        )
        return true
    }

    /**
     * Picks a message across mixed categories evenly while avoiding recent IDs
     * and never repeating the immediately previous category twice in a row.
     */
    fun selectNextMessage(context: Context, random: Random = Random.Default): MotivationalEntry {
        val prefs = getPrefs(context)
        val recentIds = prefs.getString(KEY_RECENT_IDS, "")
            ?.split(',')
            ?.map { it.trim() }
            ?.filter { it.isNotEmpty() }
            ?.toSet()
            ?: emptySet()
        val lastCategory = prefs.getString(KEY_LAST_CATEGORY, "") ?: ""

        val freshOtherCategories = Category.values().filter { cat ->
            cat.id != lastCategory && SHARED_MESSAGES.any {
                it.category == cat && !recentIds.contains(it.id)
            }
        }
        if (freshOtherCategories.isNotEmpty()) {
            val pickedCategory = freshOtherCategories[random.nextInt(freshOtherCategories.size)]
            val categoryPool = SHARED_MESSAGES.filter {
                it.category == pickedCategory && !recentIds.contains(it.id)
            }
            return categoryPool[random.nextInt(categoryPool.size)]
        }

        var fallback = SHARED_MESSAGES.filter { !recentIds.contains(it.id) }
        if (fallback.isEmpty()) {
            fallback = SHARED_MESSAGES.filter { it.category.id != lastCategory }
        }
        if (fallback.isEmpty()) {
            fallback = SHARED_MESSAGES
        }

        return fallback[random.nextInt(fallback.size)]
    }

    fun getStatusMap(context: Context): Map<String, Any?> {
        val prefs = getPrefs(context)
        val recentCsv = prefs.getString(KEY_RECENT_IDS, "") ?: ""
        val recentIds = recentCsv.split(',').filter { it.isNotBlank() }
        return mapOf(
            "enabled" to isEnabled(context),
            "nextTriggerMs" to prefs.getLong(KEY_NEXT_TRIGGER_MS, 0L),
            "lastDeliveredAtMs" to prefs.getLong(KEY_LAST_DELIVERED_AT_MS, 0L),
            "lastMessageId" to (prefs.getString(KEY_LAST_MESSAGE_ID, null)),
            "recentIds" to recentIds,
            "suppressedByUltraFocus" to FocusShieldPreferences.isUltraFocusLockActive(context)
        )
    }

    private fun recordDeliveredMessage(context: Context, entry: MotivationalEntry) {
        val prefs = getPrefs(context)
        val existing = prefs.getString(KEY_RECENT_IDS, "")
            ?.split(',')
            ?.map { it.trim() }
            ?.filter { it.isNotEmpty() && it != entry.id }
            ?.toMutableList()
            ?: mutableListOf()
        existing.add(0, entry.id)
        val trimmed = existing.take(RECENT_HISTORY_LIMIT).joinToString(",")
        prefs.edit()
            .putString(KEY_RECENT_IDS, trimmed)
            .putString(KEY_LAST_CATEGORY, entry.category.id)
            .putString(KEY_LAST_MESSAGE_ID, entry.id)
            .putLong(KEY_LAST_DELIVERED_AT_MS, System.currentTimeMillis())
            .apply()
    }

    private fun canDeliverVisibleNotification(context: Context): Boolean {
        val managerCompat = NotificationManagerCompat.from(context)
        if (!managerCompat.areNotificationsEnabled()) return false

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            val filter = nm?.currentInterruptionFilter ?: NotificationManager.INTERRUPTION_FILTER_ALL
            if (filter == NotificationManager.INTERRUPTION_FILTER_NONE) {
                return false
            }
        }
        return true
    }

    private fun registerAlarm(context: Context, triggerAtMs: Long) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        AreteAlarmHelper.scheduleAlarmSafe(alarmManager, triggerAtMs, buildAlarmPendingIntent(context))
    }

    private fun buildAlarmPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, AreteAlarmReceiver::class.java).apply {
            action = AreteAlarmReceiver.ACTION_MOTIVATIONAL_REMINDER
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getBroadcast(context, ALARM_REQ_CODE, intent, flags)
    }
}
