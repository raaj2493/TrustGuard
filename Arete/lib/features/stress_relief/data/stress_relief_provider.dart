import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/utils/date_utils.dart';

/// Single breathing phase inside a guided breathing protocol.
class BreathingPhase {
  const BreathingPhase({
    required this.label,
    required this.cue,
    required this.seconds,
    required this.targetScale,
    required this.isInhale,
  });

  final String label;
  final String cue;
  final int seconds;
  final double targetScale;
  final bool isInhale;
}

/// Complete evidence-based breathing protocol for vagal calming.
class BreathingTechnique {
  const BreathingTechnique({
    required this.id,
    required this.name,
    required this.shortLabel,
    required this.scienceNote,
    required this.bestFor,
    required this.phases,
  });

  final String id;
  final String name;
  final String shortLabel;
  final String scienceNote;
  final String bestFor;
  final List<BreathingPhase> phases;

  int get cycleSeconds => phases.fold<int>(0, (sum, p) => sum + p.seconds);
}

/// Body tension drop prompt for somatic relaxation.
class BodyScanStep {
  const BodyScanStep({
    required this.area,
    required this.instruction,
    required this.seconds,
  });

  final String area;
  final String instruction;
  final int seconds;
}

/// Persisted compassionate perspective entry created during CBT un-looping.
class CalmReframeEntry {
  const CalmReframeEntry({
    required this.id,
    required this.worrySummary,
    required this.compassionateReframe,
    required this.horizonLabel,
    required this.inControl,
    required this.createdAtIso,
  });

  final String id;
  final String worrySummary;
  final String compassionateReframe;
  final String horizonLabel;
  final bool inControl;
  final String createdAtIso;

  Map<String, dynamic> toJson() => {
        'id': id,
        'worrySummary': worrySummary,
        'compassionateReframe': compassionateReframe,
        'horizonLabel': horizonLabel,
        'inControl': inControl,
        'createdAtIso': createdAtIso,
      };

  factory CalmReframeEntry.fromJson(Map<String, dynamic> json) {
    return CalmReframeEntry(
      id: (json['id'] as String? ?? '').trim(),
      worrySummary: (json['worrySummary'] as String? ?? '').trim(),
      compassionateReframe:
          (json['compassionateReframe'] as String? ?? '').trim(),
      horizonLabel: (json['horizonLabel'] as String? ?? 'Next 10m').trim(),
      inControl: json['inControl'] as bool? ?? true,
      createdAtIso: (json['createdAtIso'] as String? ?? '').trim(),
    );
  }
}

/// Parked thought in the "Worry Vault" so the mind can stop rehearsing it now.
class WorryVaultItem {
  const WorryVaultItem({
    required this.id,
    required this.thoughtText,
    required this.triggerTag,
    required this.inControl,
    required this.createdAtIso,
    required this.reviewAfterIso,
    this.nextTinyStep = '',
  });

  final String id;
  final String thoughtText;
  final String triggerTag;
  final bool inControl;
  final String createdAtIso;
  final String reviewAfterIso;
  final String nextTinyStep;

  bool get isReadyForReview {
    final dt = DateTime.tryParse(reviewAfterIso);
    if (dt == null) return false;
    return DateTime.now().isAfter(dt);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'thoughtText': thoughtText,
        'triggerTag': triggerTag,
        'inControl': inControl,
        'createdAtIso': createdAtIso,
        'reviewAfterIso': reviewAfterIso,
        'nextTinyStep': nextTinyStep,
      };

  factory WorryVaultItem.fromJson(Map<String, dynamic> json) {
    return WorryVaultItem(
      id: (json['id'] as String? ?? '').trim(),
      thoughtText: (json['thoughtText'] as String? ?? '').trim(),
      triggerTag: (json['triggerTag'] as String? ?? 'Mind Loop').trim(),
      inControl: json['inControl'] as bool? ?? false,
      createdAtIso: (json['createdAtIso'] as String? ?? '').trim(),
      reviewAfterIso: (json['reviewAfterIso'] as String? ?? '').trim(),
      nextTinyStep: (json['nextTinyStep'] as String? ?? '').trim(),
    );
  }
}

/// Tracked historical Stress & Overthinking entry for pattern insights & logs.
class StressOverthinkingLog {
  const StressOverthinkingLog({
    required this.id,
    required this.dateIso,
    required this.timestampIso,
    required this.stressLevel,
    required this.overthinkingLevel,
    this.afterStressLevel,
    this.triggers = const [],
    this.moodTag = '',
    this.note = '',
    this.techniqueUsed = '',
    this.calmMinutes = 0,
  });

  final String id;
  final String dateIso;
  final String timestampIso;
  final int stressLevel;
  final int overthinkingLevel;
  final int? afterStressLevel;
  final List<String> triggers;
  final String moodTag;
  final String note;
  final String techniqueUsed;
  final int calmMinutes;

  int get stressDrop {
    final after = afterStressLevel;
    if (after == null) return 0;
    return (stressLevel - after).clamp(0, 10);
  }

  String get formattedTime {
    final dt = DateTime.tryParse(timestampIso);
    if (dt == null) return dateIso;
    return DateFormat('MMM d, h:mm a').format(dt);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateIso': dateIso,
        'timestampIso': timestampIso,
        'stressLevel': stressLevel,
        'overthinkingLevel': overthinkingLevel,
        if (afterStressLevel != null) 'afterStressLevel': afterStressLevel,
        'triggers': triggers,
        'moodTag': moodTag,
        'note': note,
        'techniqueUsed': techniqueUsed,
        'calmMinutes': calmMinutes,
      };

  factory StressOverthinkingLog.fromJson(Map<String, dynamic> json) {
    final rawTriggers = json['triggers'];
    final triggers = rawTriggers is List
        ? rawTriggers
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];
    return StressOverthinkingLog(
      id: (json['id'] as String? ?? '').trim(),
      dateIso: (json['dateIso'] as String? ?? AppDateUtils.todayIso).trim(),
      timestampIso: (json['timestampIso'] as String? ?? '').trim(),
      stressLevel: ((json['stressLevel'] as num?)?.toInt() ?? 5).clamp(1, 10),
      overthinkingLevel:
          ((json['overthinkingLevel'] as num?)?.toInt() ?? 5).clamp(1, 10),
      afterStressLevel: (json['afterStressLevel'] as num?)?.toInt(),
      triggers: triggers,
      moodTag: (json['moodTag'] as String? ?? '').trim(),
      note: (json['note'] as String? ?? '').trim(),
      techniqueUsed: (json['techniqueUsed'] as String? ?? '').trim(),
      calmMinutes: (json['calmMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Aggregated day summary point for 14-day Stress vs Overthinking chart.
class DailyStressChartPoint {
  const DailyStressChartPoint({
    required this.dateIso,
    required this.label,
    required this.avgStress,
    required this.avgOverthinking,
    required this.entryCount,
  });

  final String dateIso;
  final String label;
  final double avgStress;
  final double avgOverthinking;
  final int entryCount;
}

const List<String> kStressTriggers = [
  'Work / Studies',
  'Overthinking Loop',
  'Family / Partner',
  'Future Fear',
  'Health / Fatigue',
  'Self-Doubt',
  'Financial',
  'Conflict / People',
];

const List<(String id, String label, String advice, int recommendedTab, int breathIndex)>
    kInstantMoodSosPresets = [
  (
    'racing',
    'Racing Mind',
    'Slow your exhale longer than inhale (4-7-8), then shred or park the thought loop.',
    1,
    1,
  ),
  (
    'panic',
    'Chest Tight / Panic',
    'Start with 2–3 Physiological Sighs or Bilateral Left–Right tapping right now.',
    0,
    0,
  ),
  (
    'tense',
    'Tense / Frustrated',
    'Use Box Breathing (4×4) & drop jaw/shoulder tension to reset adrenaline.',
    2,
    2,
  ),
  (
    'drained',
    'Heavy / Exhausted',
    'No reading needed — hold the Touch Sanctuary pad and listen to soothing waves.',
    3,
    3,
  ),
];

const List<BreathingTechnique> kBreathingTechniques = [
  BreathingTechnique(
    id: 'sigh',
    name: 'Physiological Sigh',
    shortLabel: 'Fast Reset',
    scienceNote:
        'Double inhale pops open alveoli; slow 8s exhale triggers your vagus nerve to drop heart rate within cycles.',
    bestFor: 'Instant panic or sudden wave of stress',
    phases: [
      BreathingPhase(
        label: 'Inhale',
        cue: 'Breathe in smoothly through your nose',
        seconds: 4,
        targetScale: 0.86,
        isInhale: true,
      ),
      BreathingPhase(
        label: 'Top-Up Sip',
        cue: 'One quick extra sip of air in',
        seconds: 2,
        targetScale: 1.0,
        isInhale: true,
      ),
      BreathingPhase(
        label: 'Long Exhale',
        cue: 'Sigh everything out slowly through your mouth',
        seconds: 8,
        targetScale: 0.42,
        isInhale: false,
      ),
    ],
  ),
  BreathingTechnique(
    id: '478',
    name: '4-7-8 Deep Calm',
    shortLabel: '4-7-8 Calm',
    scienceNote:
        'Extended hold + long exhale quiets overactive mental chatter and eases tight chest anxiety.',
    bestFor: 'Racing thoughts, sleeplessness & emotional overload',
    phases: [
      BreathingPhase(
        label: 'Inhale',
        cue: 'Breathe in quietly through your nose',
        seconds: 4,
        targetScale: 1.0,
        isInhale: true,
      ),
      BreathingPhase(
        label: 'Hold Gently',
        cue: 'Let your shoulders drop loose while holding',
        seconds: 7,
        targetScale: 1.0,
        isInhale: true,
      ),
      BreathingPhase(
        label: 'Exhale',
        cue: 'Soft steady exhale — release the weight',
        seconds: 8,
        targetScale: 0.42,
        isInhale: false,
      ),
    ],
  ),
  BreathingTechnique(
    id: 'box',
    name: 'Box Breathing (4-4-4-4)',
    shortLabel: 'Box 4×4',
    scienceNote:
        'Even 4-second rhythm restores clarity and composure during high-pressure moments.',
    bestFor: 'Feeling scattered, angry, or overwhelmed',
    phases: [
      BreathingPhase(
        label: 'Inhale',
        cue: 'Draw a steady slow breath in',
        seconds: 4,
        targetScale: 1.0,
        isInhale: true,
      ),
      BreathingPhase(
        label: 'Hold',
        cue: 'Unclench jaw and pause softly',
        seconds: 4,
        targetScale: 1.0,
        isInhale: true,
      ),
      BreathingPhase(
        label: 'Exhale',
        cue: 'Let tension drain smoothly out',
        seconds: 4,
        targetScale: 0.44,
        isInhale: false,
      ),
      BreathingPhase(
        label: 'Rest',
        cue: 'Quiet stillness before the next breath',
        seconds: 4,
        targetScale: 0.44,
        isInhale: false,
      ),
    ],
  ),
  BreathingTechnique(
    id: 'coherent',
    name: 'Coherent Balance (5-5)',
    shortLabel: '5-5 Balance',
    scienceNote:
        '6 breaths per minute harmonizes heart-rate variability and settles lingering background worry.',
    bestFor: 'Daily nervous-system balance & gentle calm',
    phases: [
      BreathingPhase(
        label: 'Breathe In',
        cue: 'Smooth belly rise through your nose',
        seconds: 5,
        targetScale: 1.0,
        isInhale: true,
      ),
      BreathingPhase(
        label: 'Breathe Out',
        cue: 'Unwind and soften your shoulders',
        seconds: 5,
        targetScale: 0.44,
        isInhale: false,
      ),
    ],
  ),
];

const List<BodyScanStep> kBodyScanSteps = [
  BodyScanStep(
    area: 'Jaw & Teeth',
    instruction:
        'Part your teeth slightly. Let your tongue drop heavy from the roof of your mouth.',
    seconds: 12,
  ),
  BodyScanStep(
    area: 'Neck & Shoulders',
    instruction:
        'Drop both shoulders two inches lower away from your ears. Feel the heaviness melt off.',
    seconds: 12,
  ),
  BodyScanStep(
    area: 'Hands & Wrists',
    instruction:
        'Open curled fingers loose, shake wrists out softly, and rest warm palms open.',
    seconds: 12,
  ),
  BodyScanStep(
    area: 'Forehead & Eyes',
    instruction:
        'Smooth the spot between your eyebrows and let your cheeks rest completely soft.',
    seconds: 12,
  ),
  BodyScanStep(
    area: 'Chest & Belly Sigh',
    instruction:
        'Let your belly expand deeply, then release one long audible sigh of relief.',
    seconds: 12,
  ),
];

const List<String> kOverthinkingStarters = [
  'What if something goes wrong?',
  'I keep replaying a conversation',
  'Everything feels heavy today',
  'Scared I am falling behind',
  'Cannot switch my mind off',
];

const List<String> kCalmPerspectiveCards = [
  'Your mind is trying to protect you, not predict the future. An anxious thought is just noise — not a prophecy.',
  'You do not have to fix your entire week tonight. You only have to be gentle with the next ten quiet minutes.',
  'Thoughts are passing weather across the sky; storms feel endless while inside them, yet every single storm clears.',
  'Calm the body first and half of overthinking melts automatically. A relaxed nervous system rarely panics.',
  'Almost nothing you worried intensely about six months ago touches your peace today. You are allowed to set this down.',
  'Rest is not something you must earn by suffering first. Exhausted minds turn molehills into mountains.',
];

class StressReliefState {
  const StressReliefState({
    this.currentStressLevel = 5,
    this.currentOverthinkingLevel = 5,
    this.activeMoodPreset = 'racing',
    this.lastBeforeStress,
    this.lastAfterStress,
    this.todayCalmMinutes = 0,
    this.todaySessions = 0,
    this.totalSessionsAllTime = 0,
    this.totalThoughtsReleased = 0,
    this.lastTechniqueTitle = '',
    this.reframes = const [],
    this.worryVault = const [],
    this.logs = const [],
  });

  final int currentStressLevel;
  final int currentOverthinkingLevel;
  final String activeMoodPreset;
  final int? lastBeforeStress;
  final int? lastAfterStress;
  final int todayCalmMinutes;
  final int todaySessions;
  final int totalSessionsAllTime;
  final int totalThoughtsReleased;
  final String lastTechniqueTitle;
  final List<CalmReframeEntry> reframes;
  final List<WorryVaultItem> worryVault;
  final List<StressOverthinkingLog> logs;

  int? get lastStressDrop {
    final before = lastBeforeStress;
    final after = lastAfterStress;
    if (before == null || after == null) return null;
    final diff = before - after;
    return diff > 0 ? diff : 0;
  }

  String get moodLabel {
    final peak = currentStressLevel > currentOverthinkingLevel
        ? currentStressLevel
        : currentOverthinkingLevel;
    if (peak <= 3) return 'Calm & Grounded';
    if (peak <= 5) return 'Busy Mind / Mild Load';
    if (peak <= 7) return 'Overthinking & Tense';
    if (peak <= 8) return 'High Stress Load';
    return 'Overwhelmed — Reset Gently';
  }

  List<StressOverthinkingLog> get recent7DayLogs {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return logs.where((l) {
      final dt = DateTime.tryParse(l.timestampIso);
      if (dt == null) return l.dateIso == AppDateUtils.todayIso;
      return !dt.isBefore(cutoff);
    }).toList();
  }

  double get averageStress7Days {
    final source = recent7DayLogs.isNotEmpty ? recent7DayLogs : logs;
    if (source.isEmpty) return currentStressLevel.toDouble();
    final sum = source.fold<int>(0, (acc, e) => acc + e.stressLevel);
    return sum / source.length;
  }

  double get averageOverthinking7Days {
    final source = recent7DayLogs.isNotEmpty ? recent7DayLogs : logs;
    if (source.isEmpty) return currentOverthinkingLevel.toDouble();
    final sum = source.fold<int>(0, (acc, e) => acc + e.overthinkingLevel);
    return sum / source.length;
  }

  double get averageStressDrop {
    final withDrop = logs.where((e) => e.afterStressLevel != null).toList();
    if (withDrop.isEmpty) return 0;
    final total = withDrop.fold<int>(0, (acc, e) => acc + e.stressDrop);
    return total / withDrop.length;
  }

  Map<String, int> get triggerCounts {
    final counts = <String, int>{};
    for (final log in logs) {
      for (final t in log.triggers) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    return counts;
  }

  String? get topTrigger {
    final counts = triggerCounts;
    if (counts.isEmpty) return null;
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }

  String? get bestReliefTechnique {
    final gains = <String, List<int>>{};
    for (final log in logs) {
      if (log.techniqueUsed.isNotEmpty && log.afterStressLevel != null) {
        gains.putIfAbsent(log.techniqueUsed, () => []).add(log.stressDrop);
      }
    }
    if (gains.isEmpty) {
      final freq = <String, int>{};
      for (final log in logs) {
        if (log.techniqueUsed.isNotEmpty) {
          freq[log.techniqueUsed] = (freq[log.techniqueUsed] ?? 0) + 1;
        }
      }
      if (freq.isEmpty) return null;
      final top = freq.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      return top.first.key;
    }
    String? bestName;
    double bestAvg = -1;
    for (final entry in gains.entries) {
      final avg = entry.value.reduce((a, b) => a + b) / entry.value.length;
      if (avg > bestAvg) {
        bestAvg = avg;
        bestName = entry.key;
      }
    }
    return bestName;
  }

  /// Chronological last 14 days trend points (oldest -> newest) for charts.
  List<DailyStressChartPoint> get chart14Days {
    final byDate = <String, List<StressOverthinkingLog>>{};
    for (final log in logs) {
      byDate.putIfAbsent(log.dateIso, () => []).add(log);
    }
    final days = AppDateUtils.getDaysRange(14);
    final points = <DailyStressChartPoint>[];
    for (final d in days) {
      final iso = AppDateUtils.toIsoDate(d);
      final entries = byDate[iso] ?? const [];
      if (entries.isEmpty) continue;
      final sAvg = entries.fold<int>(0, (a, b) => a + b.stressLevel) /
          entries.length;
      final oAvg = entries.fold<int>(0, (a, b) => a + b.overthinkingLevel) /
          entries.length;
      points.add(
        DailyStressChartPoint(
          dateIso: iso,
          label: DateFormat('d/M').format(d),
          avgStress: sAvg,
          avgOverthinking: oAvg,
          entryCount: entries.length,
        ),
      );
    }
    return points;
  }

  String buildShareableSummary() {
    final buf = StringBuffer();
    buf.writeln('Areté — Stress & Overthinking Check-In Summary');
    buf.writeln('Generated: ${DateFormat('MMM d, y • h:mm a').format(DateTime.now())}');
    buf.writeln('Today Calm Minutes: $todayCalmMinutes min ($todaySessions resets)');
    buf.writeln(
      '7-Day Avg Stress: ${averageStress7Days.toStringAsFixed(1)}/10 | Avg Overthinking: ${averageOverthinking7Days.toStringAsFixed(1)}/10',
    );
    if (topTrigger != null) buf.writeln('Most Frequent Trigger: $topTrigger');
    if (bestReliefTechnique != null) {
      buf.writeln('Most Helpful Reset: $bestReliefTechnique');
    }
    buf.writeln('Recent Logs (${logs.length} saved):');
    for (final log in logs.take(10)) {
      final trig = log.triggers.isNotEmpty ? ' [${log.triggers.join(", ")}]' : '';
      final dropStr = log.afterStressLevel != null
          ? ' -> ${log.afterStressLevel}/10 after ${log.techniqueUsed}'
          : (log.techniqueUsed.isNotEmpty ? ' (${log.techniqueUsed})' : '');
      buf.writeln(
        '• ${log.formattedTime}: Stress ${log.stressLevel}/10, Overthinking ${log.overthinkingLevel}/10$dropStr$trig${log.note.isNotEmpty ? " — ${log.note}" : ""}',
      );
    }
    return buf.toString();
  }

  StressReliefState copyWith({
    int? currentStressLevel,
    int? currentOverthinkingLevel,
    String? activeMoodPreset,
    int? lastBeforeStress,
    int? lastAfterStress,
    int? todayCalmMinutes,
    int? todaySessions,
    int? totalSessionsAllTime,
    int? totalThoughtsReleased,
    String? lastTechniqueTitle,
    List<CalmReframeEntry>? reframes,
    List<WorryVaultItem>? worryVault,
    List<StressOverthinkingLog>? logs,
  }) {
    return StressReliefState(
      currentStressLevel: currentStressLevel ?? this.currentStressLevel,
      currentOverthinkingLevel:
          currentOverthinkingLevel ?? this.currentOverthinkingLevel,
      activeMoodPreset: activeMoodPreset ?? this.activeMoodPreset,
      lastBeforeStress: lastBeforeStress ?? this.lastBeforeStress,
      lastAfterStress: lastAfterStress ?? this.lastAfterStress,
      todayCalmMinutes: todayCalmMinutes ?? this.todayCalmMinutes,
      todaySessions: todaySessions ?? this.todaySessions,
      totalSessionsAllTime: totalSessionsAllTime ?? this.totalSessionsAllTime,
      totalThoughtsReleased:
          totalThoughtsReleased ?? this.totalThoughtsReleased,
      lastTechniqueTitle: lastTechniqueTitle ?? this.lastTechniqueTitle,
      reframes: reframes ?? this.reframes,
      worryVault: worryVault ?? this.worryVault,
      logs: logs ?? this.logs,
    );
  }
}

class StressReliefNotifier extends StateNotifier<StressReliefState> {
  StressReliefNotifier(this._prefs) : super(const StressReliefState()) {
    _load();
  }

  static const _kDateKey = 'stress_relief_date_key';
  static const _kStressLevel = 'stress_relief_current_level';
  static const _kOverthinkingLevel = 'stress_relief_overthinking_level';
  static const _kMoodPreset = 'stress_relief_mood_preset';
  static const _kLastBefore = 'stress_relief_last_before';
  static const _kLastAfter = 'stress_relief_last_after';
  static const _kTodayMinutes = 'stress_relief_today_minutes';
  static const _kTodaySessions = 'stress_relief_today_sessions';
  static const _kTotalSessions = 'stress_relief_total_sessions';
  static const _kTotalReleased = 'stress_relief_thoughts_released';
  static const _kLastTechnique = 'stress_relief_last_technique';
  static const _kReframesJson = 'stress_relief_reframes_v1';
  static const _kVaultJson = 'stress_relief_worry_vault_v1';
  static const _kLogsJson = 'stress_relief_logs_v2';

  final SharedPreferences? _prefs;

  void _load() {
    final prefs = _prefs;
    if (prefs == null) return;

    final today = AppDateUtils.todayIso;
    final savedDate = prefs.getString(_kDateKey);
    final isNewDay = savedDate != today;

    if (isNewDay) {
      prefs.setString(_kDateKey, today);
      prefs.setInt(_kTodayMinutes, 0);
      prefs.setInt(_kTodaySessions, 0);
    }

    final loadedReframes = _decodeList<CalmReframeEntry>(
      prefs.getString(_kReframesJson),
      CalmReframeEntry.fromJson,
      (e) => e.compassionateReframe.isNotEmpty,
    );
    final loadedVault = _decodeList<WorryVaultItem>(
      prefs.getString(_kVaultJson),
      WorryVaultItem.fromJson,
      (e) => e.thoughtText.isNotEmpty,
    );
    final loadedLogs = _decodeList<StressOverthinkingLog>(
      prefs.getString(_kLogsJson),
      StressOverthinkingLog.fromJson,
      (e) => e.id.isNotEmpty,
    );

    state = StressReliefState(
      currentStressLevel: (prefs.getInt(_kStressLevel) ?? 5).clamp(1, 10),
      currentOverthinkingLevel:
          (prefs.getInt(_kOverthinkingLevel) ?? 5).clamp(1, 10),
      activeMoodPreset: prefs.getString(_kMoodPreset) ?? 'racing',
      lastBeforeStress: prefs.getInt(_kLastBefore),
      lastAfterStress: prefs.getInt(_kLastAfter),
      todayCalmMinutes: isNewDay ? 0 : (prefs.getInt(_kTodayMinutes) ?? 0),
      todaySessions: isNewDay ? 0 : (prefs.getInt(_kTodaySessions) ?? 0),
      totalSessionsAllTime: prefs.getInt(_kTotalSessions) ?? 0,
      totalThoughtsReleased: prefs.getInt(_kTotalReleased) ?? 0,
      lastTechniqueTitle: prefs.getString(_kLastTechnique) ?? '',
      reframes: loadedReframes,
      worryVault: loadedVault,
      logs: loadedLogs,
    );
  }

  List<T> _decodeList<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
    bool Function(T) isValid,
  ) {
    if (raw == null || raw.isEmpty) return const [];
    final out = <T>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final item in decoded.whereType<Map>()) {
          final parsed = fromJson(Map<String, dynamic>.from(item));
          if (isValid(parsed)) out.add(parsed);
        }
      }
    } catch (_) {}
    return out;
  }

  Future<void> setStressLevel(int level) async {
    final clamped = level.clamp(1, 10);
    state = state.copyWith(currentStressLevel: clamped);
    await _prefs?.setInt(_kStressLevel, clamped);
  }

  Future<void> setOverthinkingLevel(int level) async {
    final clamped = level.clamp(1, 10);
    state = state.copyWith(currentOverthinkingLevel: clamped);
    await _prefs?.setInt(_kOverthinkingLevel, clamped);
  }

  Future<void> setActiveMoodPreset(String presetId) async {
    state = state.copyWith(activeMoodPreset: presetId);
    await _prefs?.setString(_kMoodPreset, presetId);
  }

  Future<void> logCheckIn({
    required int stressLevel,
    required int overthinkingLevel,
    int? afterStressLevel,
    List<String> triggers = const [],
    String moodTag = '',
    String note = '',
    String techniqueUsed = 'Manual Check-In',
    int calmMinutes = 0,
  }) async {
    final now = DateTime.now();
    final entry = StressOverthinkingLog(
      id: now.microsecondsSinceEpoch.toString(),
      dateIso: AppDateUtils.toIsoDate(now),
      timestampIso: now.toIso8601String(),
      stressLevel: stressLevel.clamp(1, 10),
      overthinkingLevel: overthinkingLevel.clamp(1, 10),
      afterStressLevel: afterStressLevel?.clamp(1, 10),
      triggers: triggers,
      moodTag: moodTag.trim(),
      note: note.trim(),
      techniqueUsed: techniqueUsed.trim(),
      calmMinutes: calmMinutes.clamp(0, 120),
    );
    final nextLogs = [entry, ...state.logs].take(180).toList();
    state = state.copyWith(
      currentStressLevel: afterStressLevel?.clamp(1, 10) ?? stressLevel.clamp(1, 10),
      currentOverthinkingLevel: overthinkingLevel.clamp(1, 10),
      lastBeforeStress: afterStressLevel != null ? stressLevel : state.lastBeforeStress,
      lastAfterStress: afterStressLevel ?? state.lastAfterStress,
      todayCalmMinutes: state.todayCalmMinutes + calmMinutes.clamp(0, 120),
      todaySessions: calmMinutes > 0 ? state.todaySessions + 1 : state.todaySessions,
      totalSessionsAllTime:
          calmMinutes > 0 ? state.totalSessionsAllTime + 1 : state.totalSessionsAllTime,
      lastTechniqueTitle: techniqueUsed.trim(),
      logs: nextLogs,
    );
    await _prefs?.setString(
      _kLogsJson,
      jsonEncode(nextLogs.map((e) => e.toJson()).toList()),
    );
    await _persistCounters();
  }

  Future<void> deleteLog(String id) async {
    final nextLogs = state.logs.where((l) => l.id != id).toList();
    state = state.copyWith(logs: nextLogs);
    await _prefs?.setString(
      _kLogsJson,
      jsonEncode(nextLogs.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> recordThoughtShredded({
    String? triggerTag,
  }) async {
    final cleanTrigger = (triggerTag ?? '').trim();
    final nextReleased = state.totalThoughtsReleased + 1;
    final nextSessions = state.todaySessions + 1;
    final nextAllTime = state.totalSessionsAllTime + 1;
    final nextMinutes = state.todayCalmMinutes + 1;

    final now = DateTime.now();
    final logEntry = StressOverthinkingLog(
      id: now.microsecondsSinceEpoch.toString(),
      dateIso: AppDateUtils.toIsoDate(now),
      timestampIso: now.toIso8601String(),
      stressLevel: state.currentStressLevel,
      overthinkingLevel: state.currentOverthinkingLevel,
      triggers: cleanTrigger.isNotEmpty ? [cleanTrigger] : const ['Overthinking Loop'],
      moodTag: state.activeMoodPreset,
      note: 'Released looping thought cleanly via Particle Shredder',
      techniqueUsed: 'Thought Shredder',
      calmMinutes: 1,
    );
    final nextLogs = [logEntry, ...state.logs].take(180).toList();

    state = state.copyWith(
      totalThoughtsReleased: nextReleased,
      todaySessions: nextSessions,
      totalSessionsAllTime: nextAllTime,
      todayCalmMinutes: nextMinutes,
      lastTechniqueTitle: 'Thought Shredder',
      logs: nextLogs,
    );
    await _prefs?.setString(
      _kLogsJson,
      jsonEncode(nextLogs.map((e) => e.toJson()).toList()),
    );
    await _persistCounters();
  }

  Future<void> parkInWorryVault({
    required String thoughtText,
    required String triggerTag,
    required bool inControl,
    String nextTinyStep = '',
    int hoursToPark = 24,
  }) async {
    final clean = thoughtText.trim();
    if (clean.isEmpty) return;
    final now = DateTime.now();
    final item = WorryVaultItem(
      id: now.microsecondsSinceEpoch.toString(),
      thoughtText: clean,
      triggerTag: triggerTag.trim().isEmpty ? 'Overthinking Loop' : triggerTag.trim(),
      inControl: inControl,
      createdAtIso: now.toIso8601String(),
      reviewAfterIso: now.add(Duration(hours: hoursToPark)).toIso8601String(),
      nextTinyStep: nextTinyStep.trim(),
    );
    final nextVault = [item, ...state.worryVault].take(30).toList();
    state = state.copyWith(worryVault: nextVault);
    await _prefs?.setString(
      _kVaultJson,
      jsonEncode(nextVault.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> releaseVaultItem(String id) async {
    final nextVault = state.worryVault.where((w) => w.id != id).toList();
    state = state.copyWith(
      worryVault: nextVault,
      totalThoughtsReleased: state.totalThoughtsReleased + 1,
    );
    await _prefs?.setString(
      _kVaultJson,
      jsonEncode(nextVault.map((e) => e.toJson()).toList()),
    );
    await _persistCounters();
  }

  Future<void> completeReliefSession({
    required String techniqueTitle,
    required int calmMinutes,
    int? afterStressLevel,
    int? afterOverthinkingLevel,
    List<String> triggers = const [],
    String note = '',
  }) async {
    final beforeStress = state.currentStressLevel;
    final afterStress = afterStressLevel?.clamp(1, 10);
    final overthinking =
        afterOverthinkingLevel?.clamp(1, 10) ?? state.currentOverthinkingLevel;
    final minsAdded = calmMinutes.clamp(1, 60);

    await logCheckIn(
      stressLevel: beforeStress,
      overthinkingLevel: overthinking,
      afterStressLevel: afterStress,
      triggers: triggers,
      moodTag: state.activeMoodPreset,
      note: note,
      techniqueUsed: techniqueTitle,
      calmMinutes: minsAdded,
    );
  }

  Future<void> saveReframe({
    required String worrySummary,
    required String compassionateReframe,
    required String horizonLabel,
    required bool inControl,
  }) async {
    final cleanReframe = compassionateReframe.trim();
    if (cleanReframe.isEmpty) return;
    final entry = CalmReframeEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      worrySummary: worrySummary.trim(),
      compassionateReframe: cleanReframe,
      horizonLabel: horizonLabel,
      inControl: inControl,
      createdAtIso: DateTime.now().toIso8601String(),
    );
    final nextList = [entry, ...state.reframes].take(20).toList();
    state = state.copyWith(
      reframes: nextList,
      todaySessions: state.todaySessions + 1,
      totalSessionsAllTime: state.totalSessionsAllTime + 1,
      todayCalmMinutes: state.todayCalmMinutes + 1,
      lastTechniqueTitle: 'CBT Perspective Check',
    );
    await _prefs?.setString(
      _kReframesJson,
      jsonEncode(nextList.map((e) => e.toJson()).toList()),
    );
    await _persistCounters();
  }

  Future<void> deleteReframe(String id) async {
    final nextList = state.reframes.where((r) => r.id != id).toList();
    state = state.copyWith(reframes: nextList);
    await _prefs?.setString(
      _kReframesJson,
      jsonEncode(nextList.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _persistCounters() async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(_kDateKey, AppDateUtils.todayIso);
    await prefs.setInt(_kStressLevel, state.currentStressLevel);
    await prefs.setInt(_kOverthinkingLevel, state.currentOverthinkingLevel);
    await prefs.setString(_kMoodPreset, state.activeMoodPreset);
    if (state.lastBeforeStress != null) {
      await prefs.setInt(_kLastBefore, state.lastBeforeStress!);
    }
    if (state.lastAfterStress != null) {
      await prefs.setInt(_kLastAfter, state.lastAfterStress!);
    }
    await prefs.setInt(_kTodayMinutes, state.todayCalmMinutes);
    await prefs.setInt(_kTodaySessions, state.todaySessions);
    await prefs.setInt(_kTotalSessions, state.totalSessionsAllTime);
    await prefs.setInt(_kTotalReleased, state.totalThoughtsReleased);
    await prefs.setString(_kLastTechnique, state.lastTechniqueTitle);
  }
}

final stressReliefProvider =
    StateNotifierProvider<StressReliefNotifier, StressReliefState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return StressReliefNotifier(prefs);
});
