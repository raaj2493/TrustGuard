import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Progressive Brain Condition levels based on daily Reel consumption.
/// Replaces random emojis with a consistent, expressive Brain Illustration that
/// visually transitions from Fresh -> Slightly Tired -> Tired / Wilted -> Visibly Distressed.
enum BrainConditionLevel {
  fresh,
  slightlyTired,
  tired,
  overloaded;

  static const int freshMax = 30;
  static const int slightlyTiredMax = 60;
  static const int tiredMax = 100;

  static BrainConditionLevel fromReelCount(int count) {
    if (count <= freshMax) return BrainConditionLevel.fresh;
    if (count <= slightlyTiredMax) return BrainConditionLevel.slightlyTired;
    if (count <= tiredMax) return BrainConditionLevel.tired;
    return BrainConditionLevel.overloaded;
  }

  String get usageLevelLabel {
    switch (this) {
      case BrainConditionLevel.fresh:
        return 'Low';
      case BrainConditionLevel.slightlyTired:
        return 'Moderate';
      case BrainConditionLevel.tired:
        return 'High';
      case BrainConditionLevel.overloaded:
        return 'Very High';
    }
  }

  String get label {
    switch (this) {
      case BrainConditionLevel.fresh:
        return 'Fresh Brain';
      case BrainConditionLevel.slightlyTired:
        return 'Slightly Tired Brain';
      case BrainConditionLevel.tired:
        return 'Tired / Wilted Brain';
      case BrainConditionLevel.overloaded:
        return 'Distressed Brain';
    }
  }

  String get shortLabel {
    switch (this) {
      case BrainConditionLevel.fresh:
        return 'Fresh';
      case BrainConditionLevel.slightlyTired:
        return 'Slightly Tired';
      case BrainConditionLevel.tired:
        return 'Wilted';
      case BrainConditionLevel.overloaded:
        return 'Distressed';
    }
  }

  String get meaningLabel {
    switch (this) {
      case BrainConditionLevel.fresh:
        return 'Fresh & Sharp';
      case BrainConditionLevel.slightlyTired:
        return 'Attention getting tired';
      case BrainConditionLevel.tired:
        return 'Excessive scrolling';
      case BrainConditionLevel.overloaded:
        return 'Heavy Reel consumption';
    }
  }

  String get subtitle {
    switch (this) {
      case BrainConditionLevel.fresh:
        return 'Your mind is fresh, clear, and deeply present. Great self-control today!';
      case BrainConditionLevel.slightlyTired:
        return 'Attention is getting tired from short-form loops. Pause soon to stay sharp.';
      case BrainConditionLevel.tired:
        return 'Excessive scrolling detected — your attention span is wilting. Take a mindful break.';
      case BrainConditionLevel.overloaded:
        return 'Heavy Reel consumption! Your brain is visibly overloaded. Step away and recharge.';
    }
  }

  String get thresholdRangeLabel {
    switch (this) {
      case BrainConditionLevel.fresh:
        return '0 – $freshMax Reels';
      case BrainConditionLevel.slightlyTired:
        return '${freshMax + 1} – $slightlyTiredMax Reels';
      case BrainConditionLevel.tired:
        return '${slightlyTiredMax + 1} – $tiredMax Reels';
      case BrainConditionLevel.overloaded:
        return '${tiredMax + 1}+ Reels';
    }
  }

  int get sampleReelCount {
    switch (this) {
      case BrainConditionLevel.fresh:
        return 5;
      case BrainConditionLevel.slightlyTired:
        return 45;
      case BrainConditionLevel.tired:
        return 80;
      case BrainConditionLevel.overloaded:
        return 130;
    }
  }

  Color accentColor({bool isMovieEdition = false}) {
    switch (this) {
      case BrainConditionLevel.fresh:
        return isMovieEdition
            ? const Color(0xFF4ADE80)
            : const Color(0xFF10B981);
      case BrainConditionLevel.slightlyTired:
        return const Color(0xFFFBBF24);
      case BrainConditionLevel.tired:
        return const Color(0xFFFB7185);
      case BrainConditionLevel.overloaded:
        return const Color(0xFFEF4444);
    }
  }

  Color secondaryColor({bool isMovieEdition = false}) {
    switch (this) {
      case BrainConditionLevel.fresh:
        return const Color(0xFF34D399);
      case BrainConditionLevel.slightlyTired:
        return const Color(0xFFF59E0B);
      case BrainConditionLevel.tired:
        return const Color(0xFFF43F5E);
      case BrainConditionLevel.overloaded:
        return const Color(0xFF991B1B);
    }
  }

  IconData get statusIcon {
    switch (this) {
      case BrainConditionLevel.fresh:
        return Icons.psychology_alt_rounded;
      case BrainConditionLevel.slightlyTired:
        return Icons.psychology_rounded;
      case BrainConditionLevel.tired:
        return Icons.spa_outlined;
      case BrainConditionLevel.overloaded:
        return Icons.bolt_rounded;
    }
  }

  /// Calculates progress (0.0 to 1.0) within the current stage toward the next threshold.
  static double stageProgress(int count) {
    if (count <= freshMax) {
      return (count / freshMax).clamp(0.0, 1.0);
    } else if (count <= slightlyTiredMax) {
      return ((count - freshMax) / (slightlyTiredMax - freshMax)).clamp(0.0, 1.0);
    } else if (count <= tiredMax) {
      return ((count - slightlyTiredMax) / (tiredMax - slightlyTiredMax)).clamp(0.0, 1.0);
    } else {
      return ((count - tiredMax) / 50.0).clamp(0.0, 1.0);
    }
  }

  /// Continuous overall brain damage progression from 0.0 (0 Reels) to 1.0 (150+ Reels).
  static double continuousDamageForCount(num count) {
    final c = count.toDouble();
    if (c <= 0) return 0.0;
    if (c <= freshMax) {
      return ((c / freshMax) * 0.25).clamp(0.0, 0.25);
    }
    if (c <= slightlyTiredMax) {
      return (0.25 + ((c - freshMax) / (slightlyTiredMax - freshMax)) * 0.27)
          .clamp(0.25, 0.52);
    }
    if (c <= tiredMax) {
      return (0.52 + ((c - slightlyTiredMax) / (tiredMax - slightlyTiredMax)) * 0.28)
          .clamp(0.52, 0.80);
    }
    final over = ((c - tiredMax) / 50.0).clamp(0.0, 1.0);
    return (0.80 + over * 0.20).clamp(0.80, 1.0);
  }

  /// Overall vitality score from 100% (0 reels) down to 5% (150+ reels).
  static int vitalityPercent(int count) {
    if (count <= 0) return 100;
    if (count <= freshMax) {
      final t = count / freshMax;
      return (100 - (t * 25)).round().clamp(75, 100);
    }
    if (count <= slightlyTiredMax) {
      final t = (count - freshMax) / (slightlyTiredMax - freshMax);
      return (75 - (t * 25)).round().clamp(50, 75);
    }
    if (count <= tiredMax) {
      final t = (count - slightlyTiredMax) / (tiredMax - slightlyTiredMax);
      return (50 - (t * 28)).round().clamp(22, 50);
    }
    final extra = (count - tiredMax).clamp(0, 60);
    return (22 - (extra * 0.2834)).round().clamp(5, 22);
  }
}

class DailyReelRecord {
  final String dateKey; // yyyy-MM-dd
  final DateTime date;
  final int count;
  final int watchSeconds;

  const DailyReelRecord({
    required this.dateKey,
    required this.date,
    required this.count,
    required this.watchSeconds,
  });

  double get averageSecondsPerReel =>
      count > 0 ? watchSeconds / count : 0.0;

  BrainConditionLevel get brainCondition =>
      BrainConditionLevel.fromReelCount(count);
}

class ReelAnalyticsData {
  final int todayCount;
  final int yesterdayCount;
  final int totalCount;
  final int sessionCount;
  final int todayWatchSeconds;
  final int yesterdayWatchSeconds;
  final int totalWatchSeconds;
  final int sessionWatchSeconds;
  final bool sessionActive;
  final bool isMonitoring;
  final bool hasAccessibilityPermission;
  final bool reelsScreenActive;
  final Map<String, int> dailyCounts;
  final Map<String, int> dailyWatchSeconds;
  final bool limitEnabled;
  final int dailyLimit;
  final int customReelGoal;
  final int? _remainingReels;
  final bool? _limitReached;
  final bool? _isBlockingActive;

  static const int defaultCustomReelGoal = 50;
  static const int minCustomReelGoal = 1;
  static const int maxCustomReelGoal = 5000;

  int get remainingReels =>
      _remainingReels ?? math.max(0, dailyLimit - todayCount);

  bool get limitReached => _limitReached ?? (todayCount >= dailyLimit);

  bool get isBlockingActive =>
      _isBlockingActive ?? (limitEnabled && limitReached);

  double get customGoalProgress =>
      customReelGoal > 0 ? (todayCount / customReelGoal).clamp(0.0, 1.0) : 0.0;

  int get customGoalRemaining => math.max(0, customReelGoal - todayCount);

  int get customGoalOverBy => math.max(0, todayCount - customReelGoal);

  bool get customGoalReached => todayCount >= customReelGoal;

  bool get customGoalExceeded => todayCount > customReelGoal;

  const ReelAnalyticsData({
    this.todayCount = 0,
    this.yesterdayCount = 0,
    this.totalCount = 0,
    this.sessionCount = 0,
    this.todayWatchSeconds = 0,
    this.yesterdayWatchSeconds = 0,
    this.totalWatchSeconds = 0,
    this.sessionWatchSeconds = 0,
    this.sessionActive = false,
    this.isMonitoring = false,
    this.hasAccessibilityPermission = false,
    this.reelsScreenActive = false,
    this.dailyCounts = const {},
    this.dailyWatchSeconds = const {},
    this.limitEnabled = false,
    this.dailyLimit = 30,
    this.customReelGoal = defaultCustomReelGoal,
    int? remainingReels,
    bool? limitReached,
    bool? isBlockingActive,
  }) : _remainingReels = remainingReels,
       _limitReached = limitReached,
       _isBlockingActive = isBlockingActive;

  ReelAnalyticsData copyWith({
    int? todayCount,
    int? yesterdayCount,
    int? totalCount,
    int? sessionCount,
    int? todayWatchSeconds,
    int? yesterdayWatchSeconds,
    int? totalWatchSeconds,
    int? sessionWatchSeconds,
    bool? sessionActive,
    bool? isMonitoring,
    bool? hasAccessibilityPermission,
    bool? reelsScreenActive,
    Map<String, int>? dailyCounts,
    Map<String, int>? dailyWatchSeconds,
    bool? limitEnabled,
    int? dailyLimit,
    int? customReelGoal,
    int? remainingReels,
    bool? limitReached,
    bool? isBlockingActive,
  }) {
    final nextToday = todayCount ?? this.todayCount;
    final nextLimitEnabled = limitEnabled ?? this.limitEnabled;
    final nextDailyLimit = (dailyLimit ?? this.dailyLimit).clamp(1, 500).toInt();
    final nextCustomGoal = (customReelGoal ?? this.customReelGoal)
        .clamp(minCustomReelGoal, maxCustomReelGoal)
        .toInt();
    final nextLimitReached = limitReached ?? (nextToday >= nextDailyLimit);
    return ReelAnalyticsData(
      todayCount: nextToday,
      yesterdayCount: yesterdayCount ?? this.yesterdayCount,
      totalCount: totalCount ?? this.totalCount,
      sessionCount: sessionCount ?? this.sessionCount,
      todayWatchSeconds: todayWatchSeconds ?? this.todayWatchSeconds,
      yesterdayWatchSeconds:
          yesterdayWatchSeconds ?? this.yesterdayWatchSeconds,
      totalWatchSeconds: totalWatchSeconds ?? this.totalWatchSeconds,
      sessionWatchSeconds: sessionWatchSeconds ?? this.sessionWatchSeconds,
      sessionActive: sessionActive ?? this.sessionActive,
      isMonitoring: isMonitoring ?? this.isMonitoring,
      hasAccessibilityPermission:
          hasAccessibilityPermission ?? this.hasAccessibilityPermission,
      reelsScreenActive: reelsScreenActive ?? this.reelsScreenActive,
      dailyCounts: dailyCounts ?? this.dailyCounts,
      dailyWatchSeconds: dailyWatchSeconds ?? this.dailyWatchSeconds,
      limitEnabled: nextLimitEnabled,
      dailyLimit: nextDailyLimit,
      customReelGoal: nextCustomGoal,
      remainingReels:
          remainingReels ?? math.max(0, nextDailyLimit - nextToday),
      limitReached: nextLimitReached,
      isBlockingActive:
          isBlockingActive ?? (nextLimitEnabled && nextLimitReached),
    );
  }

  BrainConditionLevel get brainCondition =>
      BrainConditionLevel.fromReelCount(todayCount);

  int get brainVitalityPercent =>
      BrainConditionLevel.vitalityPercent(todayCount);

  double get averageSecondsPerReelToday =>
      todayCount > 0 ? todayWatchSeconds / todayCount : 0.0;

  double get averageSecondsPerReelOverall =>
      totalCount > 0 ? totalWatchSeconds / totalCount : 0.0;

  int get vsYesterdayCountDiff => todayCount - yesterdayCount;

  int get vsYesterdayWatchSecondsDiff =>
      todayWatchSeconds - yesterdayWatchSeconds;

  int get trackedDaysCount {
    final keys = <String>{...dailyCounts.keys, ...dailyWatchSeconds.keys};
    final nonZero = keys.where(
      (k) => (dailyCounts[k] ?? 0) > 0 || (dailyWatchSeconds[k] ?? 0) > 0,
    );
    return math.max(1, nonZero.length);
  }

  double get dailyAverageCount => totalCount / trackedDaysCount;

  int get dailyAverageWatchSeconds =>
      (totalWatchSeconds / trackedDaysCount).round();

  List<DailyReelRecord> getRecentDays(int days) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final list = <DailyReelRecord>[];
    for (int i = days - 1; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      final key = _formatDateKey(d);
      final c = i == 0 ? todayCount : (dailyCounts[key] ?? 0);
      final w = i == 0 ? todayWatchSeconds : (dailyWatchSeconds[key] ?? 0);
      list.add(
        DailyReelRecord(
          dateKey: key,
          date: d,
          count: c,
          watchSeconds: w,
        ),
      );
    }
    return list;
  }

  List<DailyReelRecord> get last7Days => getRecentDays(7);

  List<DailyReelRecord> get last30Days => getRecentDays(30);

  int get weeklyReelCount =>
      last7Days.fold(0, (sum, item) => sum + item.count);

  int get weeklyWatchSeconds =>
      last7Days.fold(0, (sum, item) => sum + item.watchSeconds);

  int get monthlyReelCount =>
      last30Days.fold(0, (sum, item) => sum + item.count);

  int get monthlyWatchSeconds =>
      last30Days.fold(0, (sum, item) => sum + item.watchSeconds);

  List<DailyReelRecord> get fullHistoryNewestFirst {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = _formatDateKey(today);
    final yesterday = today.subtract(const Duration(days: 1));
    final yesterdayKey = _formatDateKey(yesterday);

    final allKeys = <String>{
      todayKey,
      yesterdayKey,
      ...dailyCounts.keys,
      ...dailyWatchSeconds.keys,
    }.toList()
      ..sort((a, b) => b.compareTo(a));

    final records = <DailyReelRecord>[];
    for (final key in allKeys) {
      final parsed = DateTime.tryParse(key);
      if (parsed == null) continue;
      final count = key == todayKey
          ? todayCount
          : key == yesterdayKey
              ? yesterdayCount
              : (dailyCounts[key] ?? 0);
      final watchSec = key == todayKey
          ? todayWatchSeconds
          : key == yesterdayKey
              ? yesterdayWatchSeconds
              : (dailyWatchSeconds[key] ?? 0);
      records.add(
        DailyReelRecord(
          dateKey: key,
          date: parsed,
          count: count,
          watchSeconds: watchSec,
        ),
      );
    }
    return records;
  }

  factory ReelAnalyticsData.fromMap(Map<String, Object?> map) {
    final rawCounts = map['dailyCounts'];
    final parsedCounts = <String, int>{};
    if (rawCounts is Map) {
      rawCounts.forEach((k, v) {
        if (k != null && v is num) {
          parsedCounts[k.toString()] = v.toInt();
        }
      });
    }

    final rawWatch = map['dailyWatchSeconds'];
    final parsedWatch = <String, int>{};
    if (rawWatch is Map) {
      rawWatch.forEach((k, v) {
        if (k != null && v is num) {
          parsedWatch[k.toString()] = v.toInt();
        }
      });
    }

    final now = DateTime.now();
    final todayKey = _formatDateKey(now);
    final yesterdayKey = _formatDateKey(now.subtract(const Duration(days: 1)));

    final todayCount =
        (map['todayCount'] as num?)?.toInt() ?? parsedCounts[todayKey] ?? 0;
    final yesterdayCount =
        (map['yesterdayCount'] as num?)?.toInt() ?? parsedCounts[yesterdayKey] ?? 0;
    final totalCount =
        (map['totalCount'] as num?)?.toInt() ?? todayCount;

    final todayWatchSec =
        (map['todayWatchSeconds'] as num?)?.toInt() ?? parsedWatch[todayKey] ?? 0;
    final yesterdayWatchSec =
        (map['yesterdayWatchSeconds'] as num?)?.toInt() ??
            parsedWatch[yesterdayKey] ??
            0;
    final totalWatchSec =
        (map['totalWatchSeconds'] as num?)?.toInt() ?? todayWatchSec;

    final limitEnabled = map['limitEnabled'] == true;
    final rawDailyLimit = (map['dailyLimit'] as num?)?.toInt() ?? 30;
    final dailyLimit = rawDailyLimit.clamp(1, 500).toInt();
    final rawCustomGoal = (map['customReelGoal'] as num?)?.toInt() ??
        defaultCustomReelGoal;
    final customReelGoal = rawCustomGoal
        .clamp(minCustomReelGoal, maxCustomReelGoal)
        .toInt();
    final remainingReels = (map['remainingReels'] as num?)?.toInt() ??
        math.max(0, dailyLimit - todayCount);
    final limitReached = map.containsKey('limitReached')
        ? map['limitReached'] == true
        : todayCount >= dailyLimit;
    final isBlockingActive = map.containsKey('isBlockingActive')
        ? map['isBlockingActive'] == true
        : (limitEnabled && limitReached);

    return ReelAnalyticsData(
      todayCount: todayCount,
      yesterdayCount: yesterdayCount,
      totalCount: math.max(totalCount, todayCount),
      sessionCount: (map['sessionCount'] as num?)?.toInt() ?? 0,
      todayWatchSeconds: todayWatchSec,
      yesterdayWatchSeconds: yesterdayWatchSec,
      totalWatchSeconds: math.max(totalWatchSec, todayWatchSec),
      sessionWatchSeconds: (map['sessionWatchSeconds'] as num?)?.toInt() ?? 0,
      sessionActive: map['sessionActive'] == true,
      isMonitoring: map['isMonitoring'] == true,
      hasAccessibilityPermission: map['hasAccessibilityPermission'] == true,
      reelsScreenActive: map['reelsScreenActive'] == true,
      dailyCounts: parsedCounts,
      dailyWatchSeconds: parsedWatch,
      limitEnabled: limitEnabled,
      dailyLimit: dailyLimit,
      customReelGoal: customReelGoal,
      remainingReels: remainingReels,
      limitReached: limitReached,
      isBlockingActive: isBlockingActive,
    );
  }

  static String _formatDateKey(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static String formatDuration(int totalSeconds, {bool compact = false}) {
    if (totalSeconds <= 0) return compact ? '0m' : '0m 0s';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h';
    }
    if (minutes > 0) {
      if (compact) return '${minutes}m';
      return seconds > 0 ? '${minutes}m ${seconds}s' : '${minutes}m';
    }
    return '${seconds}s';
  }
}

/// Continuous visual deterioration snapshot computed from exact Reel count,
/// so the brain evolves smoothly with every Reel rather than only jumping at stage cutoffs.
class BrainVisualSnapshot {
  final double count;
  final BrainConditionLevel level;
  final double damage; // 0.0 (fresh) .. 1.0 (150+ distressed)
  final double vitalityFraction; // 1.0 .. 0.05
  final Color baseBrainColor;
  final Color highlightBrainColor;
  final int crackCount;
  final double crackIntensity; // 0.0 .. 1.0
  final double bruiseOpacity; // 0.0 .. 1.0
  final double droopFactor; // 0.0 .. 1.0
  final double glowFactor; // 1.0 .. 0.35

  const BrainVisualSnapshot({
    required this.count,
    required this.level,
    required this.damage,
    required this.vitalityFraction,
    required this.baseBrainColor,
    required this.highlightBrainColor,
    required this.crackCount,
    required this.crackIntensity,
    required this.bruiseOpacity,
    required this.droopFactor,
    required this.glowFactor,
  });

  factory BrainVisualSnapshot.fromReelCount(num reelCount) {
    final c = reelCount.toDouble().clamp(0.0, 1000.0);
    final level = BrainConditionLevel.fromReelCount(c.round());
    final damage = BrainConditionLevel.continuousDamageForCount(c);
    final vitalityFraction = BrainConditionLevel.vitalityPercent(c.round()) / 100.0;

    final Color baseBrainColor;
    final Color highlightBrainColor;
    if (damage < 0.25) {
      final t = (damage / 0.25).clamp(0.0, 1.0);
      baseBrainColor = Color.lerp(
        const Color(0xFFFF8FA3),
        const Color(0xFFFA8E8A),
        t,
      )!;
      highlightBrainColor = Color.lerp(
        const Color(0xFFFFB3C1),
        const Color(0xFFFFADAA),
        t,
      )!;
    } else if (damage < 0.52) {
      final t = ((damage - 0.25) / 0.27).clamp(0.0, 1.0);
      baseBrainColor = Color.lerp(
        const Color(0xFFFA8E8A),
        const Color(0xFFD99573),
        t,
      )!;
      highlightBrainColor = Color.lerp(
        const Color(0xFFFFADAA),
        const Color(0xFFEBB18E),
        t,
      )!;
    } else if (damage < 0.80) {
      final t = ((damage - 0.52) / 0.28).clamp(0.0, 1.0);
      baseBrainColor = Color.lerp(
        const Color(0xFFD99573),
        const Color(0xFFB57288),
        t,
      )!;
      highlightBrainColor = Color.lerp(
        const Color(0xFFEBB18E),
        const Color(0xFFC98B9E),
        t,
      )!;
    } else {
      final t = ((damage - 0.80) / 0.20).clamp(0.0, 1.0);
      baseBrainColor = Color.lerp(
        const Color(0xFFB57288),
        const Color(0xFF9F2F45),
        t,
      )!;
      highlightBrainColor = Color.lerp(
        const Color(0xFFC98B9E),
        const Color(0xFFD14B5B),
        t,
      )!;
    }

    final int crackCount;
    if (c <= 30) {
      crackCount = 0;
    } else if (c <= 49) {
      crackCount = 1;
    } else if (c <= 69) {
      crackCount = 2;
    } else if (c <= 99) {
      crackCount = 3;
    } else if (c < 130) {
      crackCount = 4;
    } else {
      crackCount = 5;
    }

    final double crackIntensity =
        c <= 30 ? 0.0 : ((c - 30.0) / 120.0).clamp(0.18, 1.0);
    final double bruiseOpacity =
        c <= 42 ? 0.0 : ((c - 42.0) / 108.0).clamp(0.0, 1.0);
    final double droopFactor = damage;
    final double glowFactor = (1.0 - damage * 0.65).clamp(0.35, 1.0);

    return BrainVisualSnapshot(
      count: c,
      level: level,
      damage: damage,
      vitalityFraction: vitalityFraction,
      baseBrainColor: baseBrainColor,
      highlightBrainColor: highlightBrainColor,
      crackCount: crackCount,
      crackIntensity: crackIntensity,
      bruiseOpacity: bruiseOpacity,
      droopFactor: droopFactor,
      glowFactor: glowFactor,
    );
  }
}

/// Expressive, custom-illustrated Brain Character Widget that visually morphs
/// continuously across every Reel watched (`0-30` Fresh -> `31-60` Slightly Tired ->
/// `61-100` Wilted -> `101+` Distressed).
class BrainConditionVisualWidget extends StatelessWidget {
  final int reelCount;
  final double size;
  final bool isMovieEdition;
  final bool showVitalityPill;

  const BrainConditionVisualWidget({
    super.key,
    required this.reelCount,
    this.size = 76,
    this.isMovieEdition = false,
    this.showVitalityPill = true,
  });

  @override
  Widget build(BuildContext context) {
    final level = BrainConditionLevel.fromReelCount(reelCount);
    final primary = level.accentColor(isMovieEdition: isMovieEdition);
    final secondary = level.secondaryColor(isMovieEdition: isMovieEdition);
    final vitality = BrainConditionLevel.vitalityPercent(reelCount);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: reelCount.toDouble()),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (context, animatedCount, _) {
        final snapshot = BrainVisualSnapshot.fromReelCount(animatedCount);
        final animPrimary = Color.lerp(
          primary,
          const Color(0xFFDC2626),
          ((snapshot.damage - 0.80) / 0.20).clamp(0.0, 0.45),
        )!;
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size(size, size),
                painter: _BrainCharacterPainter(
                  snapshot: snapshot,
                  primaryColor: animPrimary,
                  secondaryColor: secondary,
                ),
              ),
              if (showVitalityPill && size >= 48)
                Positioned(
                  bottom: 0,
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: size * 0.09,
                      vertical: size * 0.022,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xEE100D14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: primary.withValues(alpha: 0.75),
                        width: 1.1,
                      ),
                    ),
                    child: Text(
                      '$vitality%',
                      style: TextStyle(
                        fontSize: (size * 0.135).clamp(8.5, 13.0),
                        fontWeight: FontWeight.w900,
                        color: primary,
                        height: 1.05,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _BrainCharacterPainter extends CustomPainter {
  final BrainVisualSnapshot snapshot;
  final Color primaryColor;
  final Color secondaryColor;

  _BrainCharacterPainter({
    required this.snapshot,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final damage = snapshot.damage;
    final level = snapshot.level;
    final count = snapshot.count;

    // 1. Soft radial aura glow (lively in Fresh, turns tense ember-crimson past 100)
    final glowAlpha = 0.24 + 0.16 * snapshot.glowFactor + (damage > 0.8 ? 0.14 : 0.0);
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          primaryColor.withValues(alpha: glowAlpha.clamp(0.15, 0.50)),
          secondaryColor.withValues(alpha: 0.14),
          Colors.transparent,
        ],
        stops: const [0.0, 0.68, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, glowPaint);

    // 2. Dark obsidian circular backdrop
    final corePaint = Paint()
      ..color = Color.lerp(
        const Color(0xFF141018),
        const Color(0xFF1E0B10),
        ((damage - 0.6) / 0.4).clamp(0.0, 1.0),
      )!
          .withValues(alpha: 0.92)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.80, corePaint);

    // 3. Outer vitality ring track + continuous active arc
    final ringRadius = radius * 0.84;
    final trackPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.062;
    canvas.drawCircle(center, ringRadius, trackPaint);

    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [secondaryColor, primaryColor, secondaryColor],
      ).createShader(Rect.fromCircle(center: center, radius: ringRadius))
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.065;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: ringRadius),
      -math.pi / 2,
      2 * math.pi * snapshot.vitalityFraction.clamp(0.05, 1.0),
      false,
      arcPaint,
    );

    // 4. Expressive Brain Character Body with continuous droop & slight exhaustion squash
    final droopY = size.height * 0.044 * snapshot.droopFactor;
    final brainCenter = Offset(center.dx, center.dy - size.height * 0.01 + droopY);
    final squashX = 1.0 + 0.055 * damage;
    final squashY = 1.0 - 0.065 * damage;
    final bw = size.width * 0.50 * squashX;
    final bh = size.height * 0.40 * squashY;

    final brainPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [snapshot.highlightBrainColor, snapshot.baseBrainColor],
      ).createShader(
        Rect.fromCenter(center: brainCenter, width: bw, height: bh),
      )
      ..style = PaintingStyle.fill;

    // Subtle dark outer stroke improves silhouette separation
    final silhouetteOutline = Paint()
      ..color = const Color(0xFF280B18).withValues(alpha: 0.45 + 0.30 * damage)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.022;

    final lobeLeft = Rect.fromCenter(
      center: Offset(brainCenter.dx - bw * 0.21, brainCenter.dy),
      width: bw * 0.58,
      height: bh * 0.92,
    );
    final lobeRight = Rect.fromCenter(
      center: Offset(brainCenter.dx + bw * 0.21, brainCenter.dy),
      width: bw * 0.58,
      height: bh * 0.92,
    );
    canvas.drawOval(lobeLeft, brainPaint);
    canvas.drawOval(lobeRight, brainPaint);
    canvas.drawCircle(
      Offset(brainCenter.dx - bw * 0.16, brainCenter.dy - bh * 0.26),
      bw * 0.22,
      brainPaint,
    );
    canvas.drawCircle(
      Offset(brainCenter.dx + bw * 0.16, brainCenter.dy - bh * 0.26),
      bw * 0.22,
      brainPaint,
    );
    if (damage >= 0.52) {
      canvas.drawOval(lobeLeft, silhouetteOutline);
      canvas.drawOval(lobeRight, silhouetteOutline);
    }

    // Specular healthy highlight when fresh (gradually dims toward 30 Reels)
    if (damage < 0.28) {
      final shimmerAlpha = ((1.0 - damage / 0.28) * 0.38).clamp(0.0, 0.38);
      final shimmerPaint = Paint()
        ..color = Colors.white.withValues(alpha: shimmerAlpha)
        ..style = PaintingStyle.fill;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(brainCenter.dx - bw * 0.22, brainCenter.dy - bh * 0.30),
          width: bw * 0.20,
          height: bh * 0.14,
        ),
        shimmerPaint,
      );
    }

    // Brain folds (gyri/sulci curves darken slightly with exhaustion)
    final foldPaint = Paint()
      ..color = Color.lerp(
        const Color(0xFF3D0C1D),
        const Color(0xFF210710),
        damage,
      )!
          .withValues(alpha: 0.34 + 0.20 * damage)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.022;

    canvas.drawLine(
      Offset(brainCenter.dx, brainCenter.dy - bh * 0.42),
      Offset(brainCenter.dx, brainCenter.dy + bh * 0.38),
      foldPaint,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(brainCenter.dx - bw * 0.24, brainCenter.dy - bh * 0.20),
        width: bw * 0.24,
        height: bh * 0.24,
      ),
      0.2,
      2.3,
      false,
      foldPaint,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(brainCenter.dx + bw * 0.24, brainCenter.dy - bh * 0.20),
        width: bw * 0.24,
        height: bh * 0.24,
      ),
      0.6,
      2.3,
      false,
      foldPaint,
    );

    // 4b. Progressive bruising patches (fade in smoothly past ~42 Reels)
    if (snapshot.bruiseOpacity > 0.02) {
      final bruiseColor = Color.lerp(
        const Color(0xFF7E4E6C),
        const Color(0xFF4B2B3F),
        damage,
      )!;
      final bruisePaint = Paint()
        ..color = bruiseColor.withValues(alpha: 0.42 * snapshot.bruiseOpacity)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(brainCenter.dx + bw * 0.28, brainCenter.dy + bh * 0.14),
        bw * 0.12,
        bruisePaint,
      );
      if (snapshot.bruiseOpacity > 0.35) {
        canvas.drawCircle(
          Offset(brainCenter.dx - bw * 0.30, brainCenter.dy + bh * 0.10),
          bw * 0.11,
          bruisePaint,
        );
      }
      if (snapshot.bruiseOpacity > 0.72) {
        canvas.drawCircle(
          Offset(brainCenter.dx - bw * 0.10, brainCenter.dy - bh * 0.30),
          bw * 0.09,
          bruisePaint,
        );
      }
    }

    // 4c. Progressive Fracture Cracks (grow smoothly as Reel count increases from 31 -> 150+)
    if (snapshot.crackCount > 0) {
      final crackStroke = Paint()
        ..color = Color.lerp(
          const Color(0xFF3E1826),
          const Color(0xFF1A050C),
          snapshot.crackIntensity,
        )!
            .withValues(alpha: (0.45 + 0.50 * snapshot.crackIntensity).clamp(0.0, 0.95))
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = size.width * (0.017 + 0.012 * snapshot.crackIntensity);

      final emberGlowPaint = Paint()
        ..color = const Color(0xFFFF6B4A)
            .withValues(alpha: ((damage - 0.72) / 0.28 * 0.48).clamp(0.0, 0.48))
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = crackStroke.strokeWidth * 1.9;

      void drawCrack(Path p) {
        if (damage > 0.72) {
          canvas.drawPath(p, emberGlowPaint);
        }
        canvas.drawPath(p, crackStroke);
      }

      // Crack 1 (emerges in Slightly Tired 31+, deepens continuously)
      final c1Scale = ((count - 30.0) / 25.0).clamp(0.35, 1.0);
      final crack1 = Path()
        ..moveTo(brainCenter.dx + bw * 0.22, brainCenter.dy - bh * 0.46)
        ..lineTo(
          brainCenter.dx + bw * (0.22 - 0.07 * c1Scale),
          brainCenter.dy - bh * (0.46 - 0.18 * c1Scale),
        )
        ..lineTo(
          brainCenter.dx + bw * (0.22 - 0.02 * c1Scale),
          brainCenter.dy - bh * (0.46 - 0.28 * c1Scale),
        );
      drawCrack(crack1);

      // Crack 2 (emerges around 50+)
      if (snapshot.crackCount >= 2) {
        final crack2 = Path()
          ..moveTo(brainCenter.dx - bw * 0.26, brainCenter.dy - bh * 0.40)
          ..lineTo(brainCenter.dx - bw * 0.18, brainCenter.dy - bh * 0.24)
          ..lineTo(brainCenter.dx - bw * 0.25, brainCenter.dy - bh * 0.14);
        drawCrack(crack2);
      }

      // Crack 3 (emerges in Wilted 70+)
      if (snapshot.crackCount >= 3) {
        final crack3 = Path()
          ..moveTo(brainCenter.dx + bw * 0.34, brainCenter.dy + bh * 0.02)
          ..lineTo(brainCenter.dx + bw * 0.25, brainCenter.dy + bh * 0.16)
          ..lineTo(brainCenter.dx + bw * 0.32, brainCenter.dy + bh * 0.28);
        drawCrack(crack3);
      }

      // Crack 4 & 5 (branching trauma fractures in Distressed 100..150+)
      if (snapshot.crackCount >= 4) {
        final crack4 = Path()
          ..moveTo(brainCenter.dx - bw * 0.36, brainCenter.dy + bh * 0.08)
          ..lineTo(brainCenter.dx - bw * 0.26, brainCenter.dy + bh * 0.22)
          ..lineTo(brainCenter.dx - bw * 0.18, brainCenter.dy + bh * 0.18);
        drawCrack(crack4);
      }
      if (snapshot.crackCount >= 5) {
        final crack5 = Path()
          ..moveTo(brainCenter.dx - bw * 0.05, brainCenter.dy - bh * 0.48)
          ..lineTo(brainCenter.dx + bw * 0.04, brainCenter.dy - bh * 0.32)
          ..lineTo(brainCenter.dx - bw * 0.04, brainCenter.dy - bh * 0.18);
        drawCrack(crack5);
      }
    }

    // 4d. Adhesive bandage appears past 65 Reels
    if (count >= 65) {
      canvas.save();
      canvas.translate(brainCenter.dx - bw * 0.20, brainCenter.dy - bh * 0.28);
      canvas.rotate(-0.36);
      final bandRect = Rect.fromCenter(
        center: Offset.zero,
        width: bw * 0.26,
        height: bh * 0.14,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bandRect, Radius.circular(size.width * 0.02)),
        Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.92),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bandRect, Radius.circular(size.width * 0.02)),
        Paint()
          ..color = const Color(0xFF92400E).withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * 0.012,
      );
      canvas.restore();
    }

    // 5. Face Expression (Eyes, Cheek/Bags, Mouth & Accessories morph smoothly)
    final facePaint = Paint()
      ..color = const Color(0xFF1E0D14)
      ..style = PaintingStyle.fill;
    final faceStrokePaint = Paint()
      ..color = const Color(0xFF1E0D14)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.028;

    final eyeY = brainCenter.dy - bh * 0.02;
    final leftEyeX = brainCenter.dx - bw * 0.20;
    final rightEyeX = brainCenter.dx + bw * 0.20;

    // Rosy healthy cheeks when fresh (dim toward 30 Reels); tired eye bags when >= 50 Reels
    if (damage <= 0.35) {
      final cheekAlpha = ((1.0 - damage / 0.35) * 0.34).clamp(0.0, 0.34);
      final cheekPaint = Paint()
        ..color = const Color(0xFFFB7185).withValues(alpha: cheekAlpha)
        ..style = PaintingStyle.fill;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(leftEyeX - bw * 0.03, eyeY + bh * 0.16),
          width: bw * 0.14,
          height: bh * 0.08,
        ),
        cheekPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(rightEyeX + bw * 0.03, eyeY + bh * 0.16),
          width: bw * 0.14,
          height: bh * 0.08,
        ),
        cheekPaint,
      );
    } else if (damage >= 0.42) {
      final bagAlpha = ((damage - 0.42) / 0.58 * 0.55).clamp(0.12, 0.58);
      final bagStroke = Paint()
        ..color = const Color(0xFF4C1D3D).withValues(alpha: bagAlpha)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = size.width * 0.018;
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(leftEyeX, eyeY + bh * 0.13),
          width: bw * 0.16,
          height: bh * 0.09,
        ),
        0.1,
        math.pi - 0.2,
        false,
        bagStroke,
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(rightEyeX, eyeY + bh * 0.13),
          width: bw * 0.16,
          height: bh * 0.09,
        ),
        0.1,
        math.pi - 0.2,
        false,
        bagStroke,
      );
    }

    switch (level) {
      case BrainConditionLevel.fresh:
        // Within 0-30: eye size & smile fullness gradually mellow as count approaches 30
        final freshT = (count / 30.0).clamp(0.0, 1.0);
        final eyeR = size.width * (0.033 - 0.004 * freshT);
        canvas.drawCircle(Offset(leftEyeX, eyeY), eyeR, facePaint);
        canvas.drawCircle(Offset(rightEyeX, eyeY), eyeR, facePaint);
        final glintPaint = Paint()..color = Colors.white;
        canvas.drawCircle(
          Offset(leftEyeX - eyeR * 0.3, eyeY - eyeR * 0.3),
          eyeR * (0.36 - 0.08 * freshT),
          glintPaint,
        );
        canvas.drawCircle(
          Offset(rightEyeX - eyeR * 0.3, eyeY - eyeR * 0.3),
          eyeR * (0.36 - 0.08 * freshT),
          glintPaint,
        );
        // Smile subtly flattens as count gets near 30
        final smileHeight = bh * (0.28 - 0.14 * freshT);
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(brainCenter.dx, brainCenter.dy + bh * (0.10 + 0.04 * freshT)),
            width: bw * (0.26 - 0.03 * freshT),
            height: smileHeight.clamp(bh * 0.10, bh * 0.28),
          ),
          0.22,
          math.pi - 0.44,
          false,
          faceStrokePaint,
        );
        // Healthy green sprout turns slightly olive & lowers slightly past 20 Reels
        final sproutColor = Color.lerp(
          const Color(0xFF4ADE80),
          const Color(0xFFA3E635),
          ((count - 15.0) / 15.0).clamp(0.0, 1.0),
        )!;
        final sproutPaint = Paint()
          ..color = sproutColor
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = size.width * 0.026;
        final topY = brainCenter.dy - bh * 0.46;
        final stemH = size.height * (0.085 - 0.02 * freshT);
        canvas.drawLine(
          Offset(brainCenter.dx, topY),
          Offset(brainCenter.dx + size.width * 0.015 * freshT, topY - stemH),
          sproutPaint,
        );
        final leafPaint = Paint()
          ..color = sproutColor
          ..style = PaintingStyle.fill;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(
              brainCenter.dx + size.width * 0.045,
              topY - stemH,
            ),
            width: size.width * (0.092 - 0.014 * freshT),
            height: size.height * 0.045,
          ),
          leafPaint,
        );
        break;

      case BrainConditionLevel.slightlyTired:
        // Within 31-60: eyelids thicken & lower slightly, mouth tilts down, sweat grows
        final mildT = ((count - 30.0) / 30.0).clamp(0.0, 1.0);
        final wEye = size.width * 0.042;
        canvas.drawLine(
          Offset(leftEyeX - wEye, eyeY - mildT * size.height * 0.008),
          Offset(leftEyeX + wEye, eyeY + mildT * size.height * 0.010),
          faceStrokePaint,
        );
        canvas.drawLine(
          Offset(rightEyeX - wEye, eyeY + mildT * size.height * 0.010),
          Offset(rightEyeX + wEye, eyeY - mildT * size.height * 0.008),
          faceStrokePaint,
        );
        // Tired wavy line transitioning toward slight frown as count hits 55-60
        final mouthTilt = (0.03 - 0.07 * mildT) * bh;
        canvas.drawLine(
          Offset(brainCenter.dx - bw * 0.12, brainCenter.dy + bh * 0.18),
          Offset(brainCenter.dx + bw * 0.12, brainCenter.dy + bh * 0.18 - mouthTilt),
          faceStrokePaint,
        );
        // Cyan sweat droplet grows cleanly across 31 -> 60
        final sweatPaint = Paint()
          ..color = const Color(0xFF38BDF8).withValues(alpha: 0.72 + 0.28 * mildT)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(
          Offset(
            brainCenter.dx + bw * 0.42,
            brainCenter.dy - bh * (0.24 - 0.08 * mildT),
          ),
          size.width * (0.028 + 0.014 * mildT),
          sweatPaint,
        );
        break;

      case BrainConditionLevel.tired:
        // Within 61-100: sad slant & frown worsen continuously toward complete exhaustion
        final wiltT = ((count - 60.0) / 40.0).clamp(0.0, 1.0);
        final wEye = size.width * 0.042;
        final slant = size.height * (0.016 + 0.010 * wiltT);
        canvas.drawLine(
          Offset(leftEyeX - wEye, eyeY + slant),
          Offset(leftEyeX + wEye, eyeY - slant * 0.65),
          faceStrokePaint,
        );
        canvas.drawLine(
          Offset(rightEyeX - wEye, eyeY - slant * 0.65),
          Offset(rightEyeX + wEye, eyeY + slant),
          faceStrokePaint,
        );
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(brainCenter.dx, brainCenter.dy + bh * 0.27),
            width: bw * 0.27,
            height: bh * (0.20 + 0.10 * wiltT),
          ),
          math.pi + 0.28,
          math.pi - 0.56,
          false,
          faceStrokePaint,
        );
        // Wilted drooping stem & leaf slump further as count hits 100
        final wiltStroke = Paint()
          ..color = const Color(0xFFFB7185)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = size.width * 0.024;
        final topY = brainCenter.dy - bh * 0.44;
        final droopEnd = size.height * (0.01 + 0.05 * wiltT);
        final wiltPath = Path()
          ..moveTo(brainCenter.dx, topY)
          ..quadraticBezierTo(
            brainCenter.dx + size.width * 0.04,
            topY - size.height * (0.08 - 0.03 * wiltT),
            brainCenter.dx + size.width * (0.10 + 0.03 * wiltT),
            topY + droopEnd,
          );
        canvas.drawPath(wiltPath, wiltStroke);
        break;

      case BrainConditionLevel.overloaded:
        // Within 101-150+: dramatic X eyes, grimace, dual lightning bolts & danger aura
        final distT = ((count - 100.0) / 50.0).clamp(0.0, 1.0);
        final d = size.width * (0.032 + 0.008 * distT);
        final xStroke = Paint()
          ..color = const Color(0xFF1E0D14)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = size.width * (0.028 + 0.008 * distT);
        canvas.drawLine(
          Offset(leftEyeX - d, eyeY - d),
          Offset(leftEyeX + d, eyeY + d),
          xStroke,
        );
        canvas.drawLine(
          Offset(leftEyeX + d, eyeY - d),
          Offset(leftEyeX - d, eyeY + d),
          xStroke,
        );
        canvas.drawLine(
          Offset(rightEyeX - d, eyeY - d),
          Offset(rightEyeX + d, eyeY + d),
          xStroke,
        );
        canvas.drawLine(
          Offset(rightEyeX + d, eyeY - d),
          Offset(rightEyeX - d, eyeY + d),
          xStroke,
        );
        // Distressed trembling grimace / open mouth grows with severity
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(brainCenter.dx, brainCenter.dy + bh * 0.21),
            width: bw * (0.20 + 0.05 * distT),
            height: bh * (0.19 + 0.06 * distT),
          ),
          facePaint,
        );
        // Primary lightning bolt + second spark emerging as damage hits severe 125-150+
        final boltPaint = Paint()
          ..color = Color.lerp(
            const Color(0xFFFBBF24),
            const Color(0xFFF97316),
            distT,
          )!
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = size.width * (0.028 + 0.006 * distT);
        final topY = brainCenter.dy - bh * 0.48;
        final bolt = Path()
          ..moveTo(brainCenter.dx + size.width * 0.03, topY - size.height * 0.11)
          ..lineTo(brainCenter.dx - size.width * 0.02, topY - size.height * 0.04)
          ..lineTo(brainCenter.dx + size.width * 0.02, topY - size.height * 0.04)
          ..lineTo(brainCenter.dx - size.width * 0.03, topY + size.height * 0.02);
        canvas.drawPath(bolt, boltPaint);

        if (distT >= 0.35) {
          final bolt2 = Path()
            ..moveTo(brainCenter.dx - size.width * 0.14, topY - size.height * 0.07)
            ..lineTo(brainCenter.dx - size.width * 0.18, topY - size.height * 0.01)
            ..lineTo(brainCenter.dx - size.width * 0.14, topY - size.height * 0.01)
            ..lineTo(brainCenter.dx - size.width * 0.17, topY + size.height * 0.04);
          canvas.drawPath(bolt2, boltPaint);
        }
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _BrainCharacterPainter oldDelegate) {
    return oldDelegate.snapshot.count != snapshot.count ||
        oldDelegate.snapshot.damage != snapshot.damage ||
        oldDelegate.snapshot.level != snapshot.level ||
        oldDelegate.primaryColor != primaryColor;
  }
}
