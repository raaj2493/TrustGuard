package com.arete.app.arete

import java.util.Locale

/**
 * Pure Kotlin Reel identity normalization and session/daily deduplication engine.
 *
 * Root causes prevented here:
 * 1. Async UI metadata hydration ("Reel by @creator" -> "@creator" -> "@creator + caption")
 *    producing 2-3 different hash strings for the same Reel.
 * 2. Pinch-to-zoom, long-press clear-mode, mute/pause taps, and "... more" caption
 *    expansions causing metadata to partially vanish or mutate without changing Reels.
 * 3. Micro-scrolls, comment scrolling, or revisiting an already-watched Reel earlier in
 *    the same session or day triggering extra increments.
 */
internal object ReelDeduplicationEngine {

    data class ReelIdentity(
        val authorKey: String?,
        val captionPrefix: String?,
        val fallbackKey: String?,
        val signatureKey: String,
        val quality: Int // 3 = author+caption, 2 = author OR caption, 1 = fallback
    )

    enum class CountDecision {
        /** Same Reel already counted, revisit of today's Reel, or insufficient evidence. */
        IGNORE,

        /** Same currently-active Reel whose metadata just hydrated; enrich record with +0 count. */
        ENRICH_EXISTING,

        /** Genuinely unseen Reel; increment counter by +1 and record identity. */
        COUNT_NEW
    }

    private val dynamicUiNoiseRegex = Regex(
        "\\b(double tap to play or pause\\.?|double tap to like\\.?|playing|paused|muted|unmuted|" +
            "tap to unmute|turn sound on|turn sound off|pinch to zoom|see translation|translated|" +
            "original audio|verified|follow|following|sponsored|suggested for you|watch on reels|" +
            "watch more reels|watch again|view insights|add comment)\\b",
        RegexOption.IGNORE_CASE
    )
    private val countMetricsRegex = Regex(
        "\\b\\d+(?:[.,]\\d+)?\\s*[kmbt]?\\s*(likes?|comments?|shares?|views?|plays?|replies|reposts?)\\b",
        RegexOption.IGNORE_CASE
    )
    private val timestampRegex = Regex("\\b\\d{1,2}:\\d{2}(?::\\d{2})?\\b")
    private val creatorPrefixRegex = Regex(
        "^(?:reels?|video|clips|photo|post|created)\\s+by\\s+",
        RegexOption.IGNORE_CASE
    )
    private val likedByRegex = Regex("\\bliked by\\s+[^.,\\n]+", RegexOption.IGNORE_CASE)
    private val moreSuffixRegex = Regex("(?:\\.{2,3}|…)?\\s*\\bmore\\b\\s*$", RegexOption.IGNORE_CASE)
    private val multiSpaceRegex = Regex("\\s+")

    /**
     * Produces a canonical normalized string stripped of transient Instagram Accessibility noise.
     */
    fun normalizeBaseText(raw: String?): String? {
        if (raw.isNullOrBlank()) return null
        val cleaned = raw
            .replace(dynamicUiNoiseRegex, " ")
            .replace(countMetricsRegex, " ")
            .replace(likedByRegex, " ")
            .replace(timestampRegex, " ")
            .replace(moreSuffixRegex, "")
            .replace(multiSpaceRegex, " ")
            .trim()
            .trim('.', ',', '·', '|', '-', ':')
            .trim()
        return cleaned.takeIf { it.length >= 2 }
    }

    /**
     * Extracts a stable lowercase creator handle/name from both video container descriptions
     * ("Reel by @chef_ana · ...") and explicit username nodes ("chef_ana").
     */
    fun normalizeAuthorKey(rawVideoDesc: String?, rawAuthor: String?): String? {
        val explicit = normalizeBaseText(rawAuthor)
            ?.removePrefix("@")
            ?.lowercase(Locale.ROOT)
            ?.take(48)
            ?.trim()
        if (!explicit.isNullOrBlank() && explicit !in genericNonAuthorTokens) {
            return explicit
        }

        val videoNorm = normalizeBaseText(rawVideoDesc) ?: return null
        val afterPrefix = videoNorm.replace(creatorPrefixRegex, "").trim()
        // If description is structured like "chef_ana · Original audio" or "chef_ana. Double tap...",
        // keep only the creator segment so async child binding converges on the same authorKey.
        val primarySegment = afterPrefix
            .split('·', '|', '\n')
            .firstOrNull()
            ?.substringBefore(". ")
            ?.trim()
            ?.removePrefix("@")
            ?.lowercase(Locale.ROOT)
            ?.take(48)
            ?.trim()
        if (!primarySegment.isNullOrBlank() && primarySegment !in genericNonAuthorTokens) {
            return primarySegment
        }
        return null
    }

    /**
     * Normalizes caption text into an expansion-invariant prefix (collapses "... more" edits and
     * ignores pure counter/status nodes).
     */
    fun normalizeCaptionKey(rawCaption: String?): String? {
        val norm = normalizeBaseText(rawCaption) ?: return null
        val lower = norm.lowercase(Locale.ROOT)
        if (lower in genericNonCaptionTokens) return null
        // Pure punctuation/digits (e.g. standalone like count "14200") isn't a unique Reel caption.
        if (lower.all { it.isDigit() || it == ',' || it == '.' || it == 'k' || it == 'm' }) {
            return null
        }
        val prefix = lower
            .replace(moreSuffixRegex, "")
            .trim()
            .take(48)
            .trim()
        return prefix.takeIf { it.length >= 4 }
    }

    fun normalizeFallbackKey(rawVideoDesc: String?): String? {
        val norm = normalizeBaseText(rawVideoDesc)?.lowercase(Locale.ROOT) ?: return null
        if (norm in genericNonAuthorTokens || norm in genericNonCaptionTokens) return null
        return norm.take(64).trim().takeIf { it.length >= 4 }
    }

    fun buildIdentity(
        videoDesc: String?,
        captionDesc: String?,
        extraAnchor: String?
    ): ReelIdentity? {
        val authorKey = normalizeAuthorKey(videoDesc, extraAnchor)
        val captionPrefix = normalizeCaptionKey(captionDesc)
        val fallbackKey = if (authorKey == null && captionPrefix == null) {
            normalizeFallbackKey(videoDesc)
        } else {
            null
        }
        if (authorKey == null && captionPrefix == null && fallbackKey == null) {
            return null
        }

        val (sig, quality) = when {
            authorKey != null && captionPrefix != null -> {
                "ac:${fnv1a64(authorKey)}:${fnv1a64(captionPrefix.take(24))}" to 3
            }
            authorKey != null -> {
                "a:${fnv1a64(authorKey)}" to 2
            }
            captionPrefix != null -> {
                "c:${fnv1a64(captionPrefix.take(24))}" to 2
            }
            else -> {
                "f:${fnv1a64(fallbackKey!!)}" to 1
            }
        }
        return ReelIdentity(
            authorKey = authorKey,
            captionPrefix = captionPrefix,
            fallbackKey = fallbackKey,
            signatureKey = sig,
            quality = quality
        )
    }

    fun areCaptionsEquivalent(a: String?, b: String?): Boolean {
        if (a == null || b == null) return false
        if (a == b) return true
        val shorterLen = minOf(a.length, b.length)
        // Truncated ("... more") -> expanded caption keeps an identical leading prefix >= 12 chars.
        if (shorterLen >= 12 && (a.startsWith(b) || b.startsWith(a))) {
            return true
        }
        return false
    }

    /**
     * Checks whether two observations refer to the exact same underlying Reel even under async
     * binding, zoom chrome hiding, or caption expansion.
     */
    fun areLikelySameReel(
        existing: ReelIdentity,
        incoming: ReelIdentity,
        allowCaptionOnlySplit: Boolean,
        allowPartialCaptionMatch: Boolean = true
    ): Boolean {
        if (existing.signatureKey == incoming.signatureKey) return true

        val sameAuthor = existing.authorKey != null &&
            incoming.authorKey != null &&
            existing.authorKey == incoming.authorKey
        val captionsCompat = areCaptionsEquivalent(existing.captionPrefix, incoming.captionPrefix)

        if (sameAuthor && captionsCompat) return true

        // One side lacks caption (async load or hidden during pinch-zoom / long-press):
        // same active viewport -> treat as the same Reel unless caption changed after a scroll.
        if (sameAuthor && allowPartialCaptionMatch &&
            (existing.captionPrefix == null || incoming.captionPrefix == null)
        ) {
            return true
        }

        // Caption matches cleanly while author bound lazily or hid on one frame
        if (captionsCompat && (existing.authorKey == null || incoming.authorKey == null)) {
            return true
        }

        // Without an explicit scroll/pager advance, same author whose longer subtree picked up another badge/comment node is still the same Reel.
        if (sameAuthor && !allowCaptionOnlySplit) {
            return true
        }

        return false
    }

    /**
     * Stateful per-day & per-viewport deduplicator. Thread-safe via synchronization inside callers.
     */
    class DailyReelTrackerState(private val maxEntries: Int = 500) {
        data class RecordedEntry(
            var identity: ReelIdentity,
            val pageIndex: Int,
            val aliasKeys: MutableSet<String>
        )

        private val history = ArrayList<RecordedEntry>()
        private var currentViewportEntry: RecordedEntry? = null
        private var currentViewportHasNoMetaCount: Boolean = false
        private var currentViewportPageIndex: Int = -1

        /**
         * Read-only pre-check used before scheduling a dwell countdown.
         * Never mutates [history] so cancelled dwell timers never poison future counts.
         */
        fun peekDecision(
            incoming: ReelIdentity?,
            pageIndex: Int,
            lastCountedPageIndex: Int,
            confirmedVerticalTransition: Boolean,
            isInitialEntry: Boolean
        ): CountDecision {
            if (incoming == null) {
                val explicitNewPagerPage = pageIndex >= 0 && pageIndex != lastCountedPageIndex &&
                    pageIndex != currentViewportPageIndex && confirmedVerticalTransition
                if (explicitNewPagerPage) return CountDecision.COUNT_NEW
                if (isInitialEntry && currentViewportEntry == null && !currentViewportHasNoMetaCount) {
                    return CountDecision.COUNT_NEW
                }
                return CountDecision.IGNORE
            }

            if (currentViewportHasNoMetaCount && currentViewportEntry == null && !confirmedVerticalTransition) {
                return CountDecision.ENRICH_EXISTING
            }

            val active = currentViewportEntry
            val pageExplicitlyChanged = pageIndex >= 0 &&
                active != null &&
                active.pageIndex >= 0 &&
                pageIndex != active.pageIndex
            val allowPartialActive = !(confirmedVerticalTransition && pageExplicitlyChanged)
            if (active != null && areLikelySameReel(
                    active.identity,
                    incoming,
                    allowCaptionOnlySplit = confirmedVerticalTransition,
                    allowPartialCaptionMatch = allowPartialActive
                )
            ) {
                return if (wouldEnrichEntry(active, incoming)) {
                    CountDecision.ENRICH_EXISTING
                } else {
                    CountDecision.IGNORE
                }
            }

            val historicMatch = findMatchingRecordedEntry(
                incoming,
                allowCaptionOnlySplit = confirmedVerticalTransition
            )
            if (historicMatch != null) {
                return if (wouldEnrichEntry(historicMatch, incoming)) {
                    CountDecision.ENRICH_EXISTING
                } else {
                    CountDecision.IGNORE
                }
            }

            return CountDecision.COUNT_NEW
        }

        /**
         * Enriches the current viewport entry in-place if [incoming] is only metadata hydration
         * for an already-counted Reel (returns true if state/aliases changed).
         */
        fun tryEnrichCurrentViewport(
            incoming: ReelIdentity?,
            pageIndex: Int,
            confirmedVerticalTransition: Boolean
        ): Boolean {
            if (incoming == null) return false
            if (currentViewportHasNoMetaCount && currentViewportEntry == null && !confirmedVerticalTransition) {
                val alreadySeen = findMatchingRecordedEntry(incoming, allowCaptionOnlySplit = false)
                val target = alreadySeen ?: addRecordedEntry(incoming, pageIndex)
                currentViewportEntry = target
                currentViewportHasNoMetaCount = false
                currentViewportPageIndex = pageIndex
                enrichEntry(target, incoming)
                return true
            }
            val active = currentViewportEntry
            val pageExplicitlyChanged = pageIndex >= 0 &&
                active != null &&
                active.pageIndex >= 0 &&
                pageIndex != active.pageIndex
            val allowPartialActive = !(confirmedVerticalTransition && pageExplicitlyChanged)
            if (active != null && areLikelySameReel(
                    active.identity,
                    incoming,
                    allowCaptionOnlySplit = confirmedVerticalTransition,
                    allowPartialCaptionMatch = allowPartialActive
                )
            ) {
                return enrichEntry(active, incoming)
            }
            val historicMatch = findMatchingRecordedEntry(
                incoming,
                allowCaptionOnlySplit = confirmedVerticalTransition
            )
            if (historicMatch != null) {
                currentViewportEntry = historicMatch
                currentViewportHasNoMetaCount = false
                currentViewportPageIndex = pageIndex
                enrichEntry(historicMatch, incoming)
                return true
            }
            return false
        }

        private fun wouldEnrichEntry(entry: RecordedEntry, incoming: ReelIdentity): Boolean {
            if (incoming.signatureKey !in entry.aliasKeys) return true
            return incoming.quality > entry.identity.quality
        }

        fun evaluateCandidate(
            incoming: ReelIdentity?,
            pageIndex: Int,
            lastCountedPageIndex: Int,
            confirmedVerticalTransition: Boolean,
            isInitialEntry: Boolean
        ): CountDecision {
            // 1. Incoming identity is NULL (zoomed chrome hidden, loading spinner, Compose node without text/desc)
            if (incoming == null) {
                // Only allow 1 fallback count per session if on an explicitly different primary ViewPager page,
                // OR very first reel when user just opened Reels and nothing has been counted in this viewport yet.
                val explicitNewPagerPage = pageIndex >= 0 && pageIndex != lastCountedPageIndex &&
                    pageIndex != currentViewportPageIndex && confirmedVerticalTransition
                if (explicitNewPagerPage) {
                    currentViewportEntry = null
                    currentViewportHasNoMetaCount = true
                    currentViewportPageIndex = pageIndex
                    return CountDecision.COUNT_NEW
                }
                if (isInitialEntry && currentViewportEntry == null && !currentViewportHasNoMetaCount) {
                    currentViewportHasNoMetaCount = true
                    currentViewportPageIndex = pageIndex
                    return CountDecision.COUNT_NEW
                }
                // Zoom / micro-jitter with missing metadata must NEVER increment an already active viewport!
                return CountDecision.IGNORE
            }

            // 2. If the current viewport was tentatively counted before metadata finished loading,
            //    attach/bind this first arriving identity IN-PLACE with 0 increment!
            if (currentViewportHasNoMetaCount && currentViewportEntry == null && !confirmedVerticalTransition) {
                val alreadySeen = findMatchingRecordedEntry(
                    incoming,
                    allowCaptionOnlySplit = false
                )
                if (alreadySeen != null) {
                    currentViewportEntry = alreadySeen
                    currentViewportHasNoMetaCount = false
                    currentViewportPageIndex = pageIndex
                    enrichEntry(alreadySeen, incoming)
                    return CountDecision.ENRICH_EXISTING
                }
                val entry = addRecordedEntry(incoming, pageIndex)
                currentViewportEntry = entry
                currentViewportHasNoMetaCount = false
                currentViewportPageIndex = pageIndex
                return CountDecision.ENRICH_EXISTING
            }

            // 3. Compare against currently active Reel in viewport first
            val active = currentViewportEntry
            val pageExplicitlyChanged = pageIndex >= 0 &&
                active != null &&
                active.pageIndex >= 0 &&
                pageIndex != active.pageIndex
            val allowPartialActive = !(confirmedVerticalTransition && pageExplicitlyChanged)
            if (active != null && areLikelySameReel(
                    active.identity,
                    incoming,
                    allowCaptionOnlySplit = confirmedVerticalTransition,
                    allowPartialCaptionMatch = allowPartialActive
                )
            ) {
                val upgraded = enrichEntry(active, incoming)
                return if (upgraded) CountDecision.ENRICH_EXISTING else CountDecision.IGNORE
            }

            // 4. Compare against ALL Reels already counted earlier today (prevents revisit/scroll-back/app-switch double counting)
            val historicMatch = findMatchingRecordedEntry(
                incoming,
                allowCaptionOnlySplit = confirmedVerticalTransition
            )
            if (historicMatch != null) {
                currentViewportEntry = historicMatch
                currentViewportHasNoMetaCount = false
                currentViewportPageIndex = pageIndex
                val upgraded = enrichEntry(historicMatch, incoming)
                return if (upgraded) CountDecision.ENRICH_EXISTING else CountDecision.IGNORE
            }

            // 5. Genuinely new Reel: record all identity aliases (author+caption AND author-only if partial)
            val entry = addRecordedEntry(incoming, pageIndex)
            currentViewportEntry = entry
            currentViewportHasNoMetaCount = false
            currentViewportPageIndex = pageIndex
            return CountDecision.COUNT_NEW
        }

        private fun findMatchingRecordedEntry(
            incoming: ReelIdentity,
            allowCaptionOnlySplit: Boolean
        ): RecordedEntry? {
            // Fast exact alias lookup from newest to oldest
            for (i in history.lastIndex downTo 0) {
                val item = history[i]
                if (incoming.signatureKey in item.aliasKeys) {
                    return item
                }
            }
            for (i in history.lastIndex downTo 0) {
                val item = history[i]
                // When matching older Reels from earlier in the day after a genuine scroll,
                // don't confuse a newly arrived same-author Reel whose caption is temporarily null
                // with an older captioned Reel by that same creator (unless historic item also had null caption).
                val allowPartialForHistory = !allowCaptionOnlySplit ||
                    (item.identity.captionPrefix == null && incoming.captionPrefix == null)
                if (areLikelySameReel(
                        item.identity,
                        incoming,
                        allowCaptionOnlySplit = allowCaptionOnlySplit,
                        allowPartialCaptionMatch = allowPartialForHistory
                    )
                ) {
                    return item
                }
            }
            return null
        }

        private fun addRecordedEntry(identity: ReelIdentity, pageIndex: Int): RecordedEntry {
            val aliases = mutableSetOf(identity.signatureKey)
            val entry = RecordedEntry(identity = identity, pageIndex = pageIndex, aliasKeys = aliases)
            history.add(entry)
            while (history.size > maxEntries) {
                history.removeAt(0)
            }
            return entry
        }

        private fun enrichEntry(entry: RecordedEntry, incoming: ReelIdentity): Boolean {
            var changed = entry.aliasKeys.add(incoming.signatureKey)
            val cur = entry.identity
            val mergedAuthor = cur.authorKey ?: incoming.authorKey
            val mergedCaption = when {
                cur.captionPrefix == null -> incoming.captionPrefix
                incoming.captionPrefix != null &&
                    incoming.captionPrefix.startsWith(cur.captionPrefix) &&
                    incoming.captionPrefix.length > cur.captionPrefix.length -> incoming.captionPrefix
                else -> cur.captionPrefix
            }
            val mergedQuality = when {
                mergedAuthor != null && mergedCaption != null -> 3
                mergedAuthor != null || mergedCaption != null -> 2
                else -> 1
            }
            val nextSig = when {
                mergedAuthor != null && mergedCaption != null ->
                    "ac:${fnv1a64(mergedAuthor)}:${fnv1a64(mergedCaption.take(24))}"
                mergedAuthor != null -> "a:${fnv1a64(mergedAuthor)}"
                mergedCaption != null -> "c:${fnv1a64(mergedCaption.take(24))}"
                else -> incoming.signatureKey
            }
            entry.aliasKeys.add(nextSig)
            if (mergedQuality > cur.quality || mergedCaption != cur.captionPrefix || mergedAuthor != cur.authorKey) {
                entry.identity = ReelIdentity(
                    authorKey = mergedAuthor,
                    captionPrefix = mergedCaption,
                    fallbackKey = cur.fallbackKey ?: incoming.fallbackKey,
                    signatureKey = nextSig,
                    quality = mergedQuality
                )
                changed = true
            }
            return changed
        }

        fun onTransientViewportLeave() {
            currentViewportEntry = null
            currentViewportHasNoMetaCount = false
            currentViewportPageIndex = -1
        }

        fun clearAll() {
            history.clear()
            onTransientViewportLeave()
        }

        fun exportSerializedEntries(): List<String> {
            return history.map { entry ->
                val a = encodeField(entry.identity.authorKey)
                val c = encodeField(entry.identity.captionPrefix)
                val f = encodeField(entry.identity.fallbackKey)
                val s = encodeField(entry.identity.signatureKey)
                val aliases = entry.aliasKeys.joinToString(",") { encodeField(it) }
                "$a|$c|$f|$s|${entry.identity.quality}|${entry.pageIndex}|$aliases"
            }
        }

        fun restoreSerializedEntries(lines: Collection<String>) {
            history.clear()
            for (line in lines) {
                val parts = line.split('|')
                if (parts.size < 6) continue
                val author = decodeField(parts[0])
                val caption = decodeField(parts[1])
                val fallback = decodeField(parts[2])
                val sig = decodeField(parts[3]) ?: continue
                val quality = parts[4].toIntOrNull() ?: 1
                val pageIdx = parts[5].toIntOrNull() ?: -1
                val aliases = mutableSetOf(sig)
                if (parts.size >= 7 && parts[6].isNotEmpty()) {
                    parts[6].split(',').mapNotNullTo(aliases) { decodeField(it) }
                }
                history.add(
                    RecordedEntry(
                        identity = ReelIdentity(author, caption, fallback, sig, quality),
                        pageIndex = pageIdx,
                        aliasKeys = aliases
                    )
                )
            }
            while (history.size > maxEntries) {
                history.removeAt(0)
            }
        }

        private fun encodeField(s: String?): String =
            if (s == null) "" else s
                .replace("%", "%25")
                .replace("|", "%7C")
                .replace(",", "%2C")
                .replace("\n", "%0A")

        private fun decodeField(s: String): String? =
            if (s.isEmpty()) null else s
                .replace("%0A", "\n")
                .replace("%2C", ",")
                .replace("%7C", "|")
                .replace("%25", "%")
    }

    /** Stable deterministic 64-bit FNV-1a hash encoded in base36 (immune to JVM String.hashCode collisions). */
    private fun fnv1a64(input: String): String {
        var hash = -0x340d631b7bdddcdbL
        for (ch in input) {
            hash = hash xor ch.code.toLong()
            hash *= 0x100000001b3L
        }
        return java.lang.Long.toUnsignedString(hash, 36)
    }

    private val genericNonAuthorTokens = setOf(
        "reel", "reels", "video", "audio", "camera", "mute", "unmute",
        "like", "comment", "share", "more", "home", "search", "profile",
        "instagram", "create a reel"
    )

    private val genericNonCaptionTokens = setOf(
        "reels", "reel", "original audio", "audio", "follow", "following",
        "like", "comment", "share", "more", "translate", "see translation",
        "send", "remix", "sponsored", "suggested for you"
    )
}
