import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/theme/movie_edition_theme.dart';
import '../../../core/theme/scenic_theme_extension.dart';
import '../../../core/widgets/arete_card.dart';
import '../../focus/presentation/ambient_soundscape_controller.dart';
import '../data/stress_relief_provider.dart';
import 'stress_body_touch_tabs.dart';
import 'stress_painters.dart';
import 'stress_tracker_tab.dart';
import 'stress_unloop_tab.dart';

/// Extraordinary, theme-reactive Stress Control, Overthinking Relief,
/// Custom Calming Music Studio, and Long-Term Tracker screen.
class StressReliefScreen extends ConsumerStatefulWidget {
  const StressReliefScreen({super.key});

  @override
  ConsumerState<StressReliefScreen> createState() => _StressReliefScreenState();
}

class _StressReliefScreenState extends ConsumerState<StressReliefScreen> {
  int _selectedModeIndex = 0;
  int _recommendedBreathIndex = 0;

  static const _modes = <(String id, IconData icon, String label)>[
    ('breathe', Icons.air_rounded, 'Breathe'),
    ('unloop', Icons.psychology_alt_rounded, 'Un-loop'),
    ('body', Icons.self_improvement_rounded, 'Body'),
    ('touch', Icons.water_drop_outlined, 'Touch'),
    ('track', Icons.insights_rounded, 'Track'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(stressReliefProvider);
    final notifier = ref.read(stressReliefProvider.notifier);
    final isMovieEdition = theme.extension<MovieEditionTheme>() != null ||
        theme.extension<ScenicThemeExtension>() != null;

    return Scaffold(
      backgroundColor: AreteScreenCanvas.hasParentBackdropOf(context)
          ? Colors.transparent
          : null,
      appBar: AppBar(
        title: Row(
          children: [
            Icon(
              Icons.self_improvement_rounded,
              color: theme.colorScheme.primary,
              size: 24,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Stress & Overthinking Control',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const ValueKey('stress_log_checkin_btn'),
            tooltip: 'Log Stress & Overthinking Check-In',
            icon: Icon(
              Icons.add_chart_rounded,
              color: theme.colorScheme.primary,
            ),
            onPressed: () => _showCheckInSheet(
              context,
              techniqueTitle: 'Manual Check-In',
              defaultMinutes: 0,
              isPostRelief: false,
            ),
          ),
        ],
      ),
      body: AreteScreenCanvas(
        seedOffset: 4,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StressHeroDashboardCard(
              state: state,
              isMovieEdition: isMovieEdition,
              onStressChanged: notifier.setStressLevel,
              onOverthinkingChanged: notifier.setOverthinkingLevel,
              onQuickLog: () => _showCheckInSheet(
                context,
                techniqueTitle: 'Manual Check-In',
                defaultMinutes: 0,
                isPostRelief: false,
              ),
              onMoodSosSelected: (presetId, recommendedTab, breathIdx) async {
                HapticFeedback.selectionClick();
                await notifier.setActiveMoodPreset(presetId);
                if (!mounted) return;
                setState(() {
                  _selectedModeIndex = recommendedTab;
                  _recommendedBreathIndex = breathIdx;
                });
              },
            ),
            const SizedBox(height: 14),
            _ModeSelectorBar(
              modes: _modes,
              selectedIndex: _selectedModeIndex,
              onSelect: (idx) {
                HapticFeedback.selectionClick();
                setState(() => _selectedModeIndex = idx);
              },
            ),
            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: switch (_selectedModeIndex) {
                0 => _SacredBreathingStudioTab(
                    key: ValueKey('tab_breathe_$_recommendedBreathIndex'),
                    initialTechniqueIndex: _recommendedBreathIndex,
                    onSessionCompleted: (title, mins) => _showCheckInSheet(
                      context,
                      techniqueTitle: title,
                      defaultMinutes: mins,
                      isPostRelief: true,
                    ),
                  ),
                1 => StressUnloopTab(
                    key: const ValueKey('tab_unloop'),
                    state: state,
                    onShredThought: notifier.recordThoughtShredded,
                    onParkVault: notifier.parkInWorryVault,
                    onReleaseVaultItem: notifier.releaseVaultItem,
                    onSaveReframe: notifier.saveReframe,
                    onDeleteReframe: notifier.deleteReframe,
                  ),
                2 => StressBodyCalmTab(
                    key: const ValueKey('tab_body'),
                    onCompleteExercise: (title, mins) => _showCheckInSheet(
                      context,
                      techniqueTitle: title,
                      defaultMinutes: mins,
                      isPostRelief: true,
                    ),
                  ),
                3 => StressTouchSanctuaryTab(
                    key: const ValueKey('tab_touch'),
                    onFeltLighter: () => _showCheckInSheet(
                      context,
                      techniqueTitle: 'Liquid Aurora Sanctuary',
                      defaultMinutes: 2,
                      isPostRelief: true,
                    ),
                  ),
                _ => StressTrackerTab(
                    key: const ValueKey('tab_track'),
                    state: state,
                    onOpenLogSheet: () => _showCheckInSheet(
                      context,
                      techniqueTitle: 'Manual Check-In',
                      defaultMinutes: 0,
                      isPostRelief: false,
                    ),
                    onDeleteLog: notifier.deleteLog,
                  ),
              },
            ),
          ],
        ),
      ),
      ),
    );
  }

  Future<void> _showCheckInSheet(
    BuildContext context, {
    required String techniqueTitle,
    required int defaultMinutes,
    required bool isPostRelief,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _StressCheckInSheet(
        techniqueTitle: techniqueTitle,
        defaultMinutes: defaultMinutes,
        isPostRelief: isPostRelief,
      ),
    );
  }
}

class _StressCheckInSheet extends ConsumerStatefulWidget {
  const _StressCheckInSheet({
    required this.techniqueTitle,
    required this.defaultMinutes,
    required this.isPostRelief,
  });

  final String techniqueTitle;
  final int defaultMinutes;
  final bool isPostRelief;

  @override
  ConsumerState<_StressCheckInSheet> createState() =>
      _StressCheckInSheetState();
}

class _StressCheckInSheetState extends ConsumerState<_StressCheckInSheet> {
  final TextEditingController _noteController = TextEditingController();
  late int _beforeStress;
  late int _stressVal;
  late int _overthinkingVal;
  final Set<String> _selectedTriggers = {};

  @override
  void initState() {
    super.initState();
    final current = ref.read(stressReliefProvider);
    _beforeStress = current.currentStressLevel;
    _stressVal = widget.isPostRelief
        ? (_beforeStress - 2).clamp(1, 10)
        : current.currentStressLevel;
    _overthinkingVal = current.currentOverthinkingLevel;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notifier = ref.read(stressReliefProvider.notifier);
    final currentState = ref.read(stressReliefProvider);
    final drop =
        widget.isPostRelief ? (_beforeStress - _stressVal).clamp(0, 10) : 0;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outline.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.isPostRelief
                    ? 'How does your mind feel now?'
                    : 'Log Stress & Overthinking',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.isPostRelief
                    ? '${widget.techniqueTitle} • Before: $_beforeStress/10 → Now: $_stressVal/10${drop > 0 ? " (-$drop lighter)" : ""}'
                    : 'Save how you feel to track triggers and patterns over time.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Stress Level: $_stressVal / 10',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Slider(
                key: const ValueKey('sheet_stress_slider'),
                value: _stressVal.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setState(() => _stressVal = v.round());
                },
              ),
              Text(
                'Overthinking / Mind Loops: $_overthinkingVal / 10',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Slider(
                key: const ValueKey('sheet_overthinking_slider'),
                value: _overthinkingVal.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setState(() => _overthinkingVal = v.round());
                },
              ),
              const SizedBox(height: 6),
              Text(
                'What triggered this? (optional)',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: kStressTriggers.map((tag) {
                  final picked = _selectedTriggers.contains(tag);
                  return FilterChip(
                    label: Text(tag, style: const TextStyle(fontSize: 11.5)),
                    selected: picked,
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedTriggers.add(tag);
                        } else {
                          _selectedTriggers.remove(tag);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('sheet_stress_note_input'),
                controller: _noteController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'What is causing this or what helped settle it?',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('save_calm_checkout_btn'),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    if (widget.isPostRelief) {
                      await notifier.completeReliefSession(
                        techniqueTitle: widget.techniqueTitle,
                        calmMinutes: widget.defaultMinutes > 0
                            ? widget.defaultMinutes
                            : 1,
                        afterStressLevel: _stressVal,
                        afterOverthinkingLevel: _overthinkingVal,
                        triggers: _selectedTriggers.toList(),
                        note: _noteController.text.trim(),
                      );
                    } else {
                      await notifier.logCheckIn(
                        stressLevel: _stressVal,
                        overthinkingLevel: _overthinkingVal,
                        triggers: _selectedTriggers.toList(),
                        moodTag: currentState.activeMoodPreset,
                        note: _noteController.text.trim(),
                        techniqueUsed: 'Manual Check-In',
                        calmMinutes: 0,
                      );
                    }
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          widget.isPostRelief && drop > 0
                              ? 'Stress dropped by $drop point(s) and saved to Track.'
                              : 'Check-in saved to your Stress & Overthinking Tracker.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    widget.isPostRelief ? 'Save Check-In' : 'Save to Tracker',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StressHeroDashboardCard extends StatelessWidget {
  const _StressHeroDashboardCard({
    required this.state,
    required this.isMovieEdition,
    required this.onStressChanged,
    required this.onOverthinkingChanged,
    required this.onQuickLog,
    required this.onMoodSosSelected,
  });

  final StressReliefState state;
  final bool isMovieEdition;
  final ValueChanged<int> onStressChanged;
  final ValueChanged<int> onOverthinkingChanged;
  final VoidCallback onQuickLog;
  final Future<void> Function(String presetId, int tabIdx, int breathIdx)
      onMoodSosSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final drop = state.lastStressDrop;
    final activeSos = kInstantMoodSosPresets.firstWhere(
      (p) => p.$1 == state.activeMoodPreset,
      orElse: () => kInstantMoodSosPresets.first,
    );

    return AreteCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    state.moodLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer
                      .withValues(alpha: isMovieEdition ? 0.55 : 0.78),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${state.todayCalmMinutes}m calm • ${state.logs.length} logs',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Dual Sliders: Stress + Overthinking
          Row(
            children: [
              Expanded(
                child: Text(
                  'Stress: ${state.currentStressLevel}/10',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'Overthinking: ${state.currentOverthinkingLevel}/10',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.secondary,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Slider(
                  key: const ValueKey('stress_level_slider'),
                  value: state.currentStressLevel.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  onChanged: (val) => onStressChanged(val.round()),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Slider(
                  key: const ValueKey('overthinking_level_slider'),
                  activeColor: theme.colorScheme.secondary,
                  value: state.currentOverthinkingLevel.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  onChanged: (val) => onOverthinkingChanged(val.round()),
                ),
              ),
            ],
          ),

          // Instant Mood SOS Picker
          Text(
            'Right now I feel... (tap for best reset)',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: kInstantMoodSosPresets.map((preset) {
                final selected = preset.$1 == state.activeMoodPreset;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      preset.$2,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: selected,
                    onSelected: (_) =>
                        onMoodSosSelected(preset.$1, preset.$4, preset.$5),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.38),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    drop != null && drop > 0
                        ? 'Last relief: ${state.lastBeforeStress} → ${state.lastAfterStress} (-$drop stress) • ${activeSos.$3}'
                        : activeSos.$3,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  key: const ValueKey('hero_quick_log_btn'),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onQuickLog,
                  child: const Text(
                    'Save Log',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeSelectorBar extends StatelessWidget {
  const _ModeSelectorBar({
    required this.modes,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<(String id, IconData icon, String label)> modes;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(modes.length, (i) {
          final (_, icon, label) = modes[i];
          final active = i == selectedIndex;
          return Padding(
            padding: EdgeInsets.only(right: i == modes.length - 1 ? 0 : 8),
            child: InkWell(
              key: ValueKey('stress_mode_$i'),
              borderRadius: BorderRadius.circular(999),
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                decoration: BoxDecoration(
                  color: active
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surface.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: active
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outline.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: active
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: active
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// =============================================================================
// TAB 1: SACRED LOTUS BREATHING STUDIO & CUSTOM MUSIC SOUNDSCAPES
// =============================================================================

class _SacredBreathingStudioTab extends ConsumerStatefulWidget {
  const _SacredBreathingStudioTab({
    super.key,
    required this.initialTechniqueIndex,
    required this.onSessionCompleted,
  });

  final int initialTechniqueIndex;
  final void Function(String title, int minutes) onSessionCompleted;

  @override
  ConsumerState<_SacredBreathingStudioTab> createState() =>
      _SacredBreathingStudioTabState();
}

class _SacredBreathingStudioTabState
    extends ConsumerState<_SacredBreathingStudioTab>
    with SingleTickerProviderStateMixin {
  late int _techIndex;
  int _durationMinutes = 2;
  bool _hapticsEnabled = true;
  bool _isRunning = false;

  int _phaseIndex = 0;
  int _phaseSecondRemaining = 0;
  int _sessionSecondsRemaining = 120;
  double _fromScale = 0.48;
  double _toScale = 0.48;
  double _phaseElapsed = 0.0;

  late final AnimationController _ambientTicker;
  Timer? _tickTimer;

  BreathingTechnique get _technique => kBreathingTechniques[_techIndex];

  @override
  void initState() {
    super.initState();
    _techIndex =
        widget.initialTechniqueIndex.clamp(0, kBreathingTechniques.length - 1);
    _phaseSecondRemaining = _technique.phases.first.seconds;
    _ambientTicker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _ambientTicker.dispose();
    super.dispose();
  }

  void _selectTechnique(int idx) {
    _tickTimer?.cancel();
    setState(() {
      _techIndex = idx;
      _isRunning = false;
      _phaseIndex = 0;
      _phaseSecondRemaining = _technique.phases.first.seconds;
      _sessionSecondsRemaining = _durationMinutes * 60;
      _fromScale = 0.48;
      _toScale = 0.48;
      _phaseElapsed = 0.0;
    });
  }

  void _selectDuration(int mins) {
    setState(() {
      _durationMinutes = mins;
      if (!_isRunning) {
        _sessionSecondsRemaining = mins * 60;
      }
    });
  }

  void _toggleStartPause() {
    if (_isRunning) {
      _tickTimer?.cancel();
      setState(() => _isRunning = false);
      return;
    }

    if (_sessionSecondsRemaining <= 0) {
      _sessionSecondsRemaining = _durationMinutes * 60;
      _phaseIndex = 0;
      _phaseSecondRemaining = _technique.phases.first.seconds;
      _fromScale = 0.45;
      _phaseElapsed = 0.0;
    }

    if (_hapticsEnabled) HapticFeedback.lightImpact();

    final firstPhase = _technique.phases[_phaseIndex];
    setState(() {
      _isRunning = true;
      _toScale = firstPhase.targetScale;
    });

    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted || !_isRunning) return;
      setState(() {
        final curPhase = _technique.phases[_phaseIndex];
        _phaseElapsed += 0.05;
        final totalPhaseSec = curPhase.seconds.toDouble();
        _phaseSecondRemaining =
            (totalPhaseSec - _phaseElapsed).ceil().clamp(1, curPhase.seconds);

        if ((timer.tick % 20) == 0) {
          _sessionSecondsRemaining =
              (_sessionSecondsRemaining - 1).clamp(0, 3600);
          if (_sessionSecondsRemaining == 0) {
            _tickTimer?.cancel();
            _isRunning = false;
            _fromScale = 0.48;
            _toScale = 0.48;
            _phaseElapsed = 0.0;
            if (_hapticsEnabled) HapticFeedback.mediumImpact();
            final name = _technique.name;
            final mins = _durationMinutes;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) widget.onSessionCompleted(name, mins);
            });
            return;
          }
        }

        if (_phaseElapsed >= totalPhaseSec) {
          _fromScale = curPhase.targetScale;
          _phaseIndex = (_phaseIndex + 1) % _technique.phases.length;
          final nextPhase = _technique.phases[_phaseIndex];
          _toScale = nextPhase.targetScale;
          _phaseElapsed = 0.0;
          _phaseSecondRemaining = nextPhase.seconds;
          if (_hapticsEnabled) {
            nextPhase.isInhale
                ? HapticFeedback.selectionClick()
                : HapticFeedback.lightImpact();
          }
        }
      });
    });
  }

  String _formatClock(int totalSec) {
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = _technique.phases[_phaseIndex];
    final soundState = ref.watch(ambientSoundscapeProvider);
    final soundCtrl = ref.read(ambientSoundscapeProvider.notifier);

    final phaseFraction =
        (_phaseElapsed / phase.seconds).clamp(0.0, 1.0);
    final eased = Curves.easeInOutSine.transform(phaseFraction);
    final animatedScale = _isRunning
        ? (_fromScale + (_toScale - _fromScale) * eased)
        : 0.48;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(kBreathingTechniques.length, (i) {
              final tech = kBreathingTechniques[i];
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(tech.shortLabel),
                  selected: i == _techIndex,
                  onSelected: (_) => _selectTechnique(i),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 12),

        // Living Lotus Breathing Studio Card
        AreteCard(
          borderRadius: 26,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _technique.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _technique.bestFor,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: _hapticsEnabled
                        ? 'Haptic Pulse ON'
                        : 'Haptic Pulse OFF',
                    icon: Icon(
                      _hapticsEnabled
                          ? Icons.vibration_rounded
                          : Icons.notifications_off_outlined,
                      color: _hapticsEnabled
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    onPressed: () {
                      setState(() => _hapticsEnabled = !_hapticsEnabled);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: 230,
                height: 230,
                child: AnimatedBuilder(
                  animation: _ambientTicker,
                  builder: (context, _) {
                    final idleWave = _isRunning
                        ? animatedScale
                        : 0.48 +
                            0.04 *
                                math.sin(_ambientTicker.value * math.pi * 4);
                    return CustomPaint(
                      painter: SacredBreathingPainter(
                        scaleProgress: idleWave,
                        orbitAngle: _ambientTicker.value * 2 * math.pi,
                        phaseFraction: _isRunning ? phaseFraction : 0.0,
                        isRunning: _isRunning,
                        primary: theme.colorScheme.primary,
                        secondary: theme.colorScheme.secondary,
                        tertiary: theme.colorScheme.tertiary,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _isRunning ? '$_phaseSecondRemaining' : 'Ready',
                              style: TextStyle(
                                fontSize: _isRunning ? 34 : 20,
                                fontWeight: FontWeight.w900,
                                color: theme.colorScheme.onPrimary,
                              ),
                            ),
                            Text(
                              phase.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onPrimary
                                    .withValues(alpha: 0.94),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              Text(
                phase.cue,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Session remaining: ${_formatClock(_sessionSecondsRemaining)}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [1, 2, 3, 5].map((mins) {
                  return ChoiceChip(
                    label: Text('${mins}m'),
                    selected: _durationMinutes == mins,
                    onSelected: (_) => _selectDuration(mins),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('breathing_start_pause_btn'),
                      onPressed: _toggleStartPause,
                      icon: Icon(
                        _isRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(
                        _isRunning ? 'Pause' : 'Start Breathing',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: OutlinedButton(
                      onPressed: () {
                        _tickTimer?.cancel();
                        setState(() {
                          _isRunning = false;
                          _fromScale = 0.48;
                          _toScale = 0.48;
                          _phaseElapsed = 0.0;
                        });
                        widget.onSessionCompleted(
                          _technique.name,
                          _durationMinutes,
                        );
                      },
                      child: const Text(
                        'I Feel Lighter',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _technique.scienceNote,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Calming Soundscapes + Custom Music Uploader
        AreteCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.music_note_rounded,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Calming Sound & Custom Music',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('calm_sound_play_toggle_btn'),
                    icon: Icon(
                      soundState.isPlaying
                          ? Icons.stop_circle_rounded
                          : Icons.play_circle_fill_rounded,
                      color: theme.colorScheme.primary,
                      size: 30,
                    ),
                    onPressed: () => soundCtrl.togglePlay(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Choose built-in soothing soundscapes or upload any calming music / audio file from your phone.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final item in const [
                    ('ocean', '🌊 Ocean Waves'),
                    ('alpha', '✨ 432Hz Calm'),
                    ('rain', '🌧️ Gentle Rain'),
                    ('forest', '🌲 Forest Wind'),
                    ('cafe', '☕ Warm Hum'),
                  ])
                    ChoiceChip(
                      label: Text(item.$2),
                      selected: soundState.activeSound == item.$1,
                      onSelected: (_) async {
                        await soundCtrl.selectSoundscape(item.$1);
                        if (!soundState.isPlaying) {
                          await soundCtrl.play();
                        }
                      },
                    ),
                  ActionChip(
                    key: const ValueKey('add_custom_calm_music_btn'),
                    avatar: Icon(
                      soundState.customTrackPath != null
                          ? Icons.library_music_rounded
                          : Icons.upload_file_rounded,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    label: Text(
                      soundState.customTrackName != null
                          ? '🎵 My Music'
                          : '+ Add Custom Music',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: soundState.isCustom
                            ? theme.colorScheme.primary
                            : null,
                      ),
                    ),
                    onPressed: () async {
                      if (soundState.customTrackPath != null &&
                          !soundState.isCustom) {
                        await soundCtrl.selectSoundscape('custom');
                        if (!soundState.isPlaying) await soundCtrl.play();
                      } else {
                        final picked = await soundCtrl.pickCustomAudioFile();
                        if (!picked && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('No audio file selected'),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
              if (soundState.customTrackName != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.audiotrack_rounded,
                        size: 17,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          soundState.customTrackName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => soundCtrl.pickCustomAudioFile(),
                        child: const Text('Change'),
                      ),
                    ],
                  ),
                ),
              ],
              if (soundState.isPlaying) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.volume_down_rounded, size: 18),
                    Expanded(
                      child: Slider(
                        value: soundState.volume,
                        onChanged: soundCtrl.setVolume,
                      ),
                    ),
                    const Icon(Icons.volume_up_rounded, size: 18),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
