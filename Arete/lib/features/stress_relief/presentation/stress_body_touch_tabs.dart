import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/arete_card.dart';
import '../data/stress_relief_provider.dart';
import 'stress_painters.dart';

/// Nervous-System Body Reset Tab featuring:
/// 1) Bilateral EMDR Butterfly Calm Tapping (Left ↔ Right alternating pacer)
/// 2) Interactive 5-4-3-2-1 Sensory Sanctuary
/// 3) 60-Second Guided Body Tension Drop
class StressBodyCalmTab extends StatefulWidget {
  const StressBodyCalmTab({
    super.key,
    required this.onCompleteExercise,
  });

  final void Function(String title, int minutes) onCompleteExercise;

  @override
  State<StressBodyCalmTab> createState() => _StressBodyCalmTabState();
}

class _StressBodyCalmTabState extends State<StressBodyCalmTab> {
  // 1) EMDR Bilateral Tapping Pacer
  bool _bilateralRunning = false;
  bool _leftActive = true;
  int _bilateralBeats = 0;
  Timer? _bilateralTimer;

  // 2) 5-4-3-2-1 Sensory Grounding
  static const _groundingStages = [
    (
      count: 5,
      sense: 'See',
      prompt: 'Look around slowly and tap 5 quiet objects you can see.',
    ),
    (
      count: 4,
      sense: 'Feel',
      prompt: 'Notice 4 physical feelings (chair, feet on floor, cool air, fabric).',
    ),
    (
      count: 3,
      sense: 'Hear',
      prompt: 'Listen softly for 3 subtle sounds in or outside the room.',
    ),
    (
      count: 2,
      sense: 'Breathe',
      prompt: 'Take 2 slow nasal breaths and notice the air or scent.',
    ),
    (
      count: 1,
      sense: 'Anchor',
      prompt: 'Tap once and whisper: "Right now, in this moment, I am safe."',
    ),
  ];

  int _stageIdx = 0;
  int _tappedInStage = 0;
  bool _groundingDone = false;

  // 3) 60s Body Tension Scan
  bool _scanRunning = false;
  int _scanStepIdx = 0;
  int _scanSecLeft = kBodyScanSteps.first.seconds;
  Timer? _scanTimer;

  @override
  void dispose() {
    _bilateralTimer?.cancel();
    _scanTimer?.cancel();
    super.dispose();
  }

  void _toggleBilateral() {
    if (_bilateralRunning) {
      _bilateralTimer?.cancel();
      setState(() => _bilateralRunning = false);
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      _bilateralRunning = true;
      _bilateralBeats = 0;
      _leftActive = true;
    });
    _bilateralTimer?.cancel();
    _bilateralTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (!mounted || !_bilateralRunning) return;
      HapticFeedback.selectionClick();
      setState(() {
        _leftActive = !_leftActive;
        _bilateralBeats++;
        if (_bilateralBeats >= 34) {
          _bilateralTimer?.cancel();
          _bilateralRunning = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              widget.onCompleteExercise('Bilateral EMDR Calm Tapping', 1);
            }
          });
        }
      });
    });
  }

  void _tapSideManual(bool isLeft) {
    HapticFeedback.selectionClick();
    setState(() {
      _leftActive = !isLeft;
      _bilateralBeats++;
    });
  }

  void _tapGroundingOrb() {
    if (_groundingDone) return;
    HapticFeedback.selectionClick();
    final targetCount = _groundingStages[_stageIdx].count;
    setState(() {
      _tappedInStage++;
      if (_tappedInStage >= targetCount) {
        if (_stageIdx + 1 < _groundingStages.length) {
          _stageIdx++;
          _tappedInStage = 0;
          HapticFeedback.lightImpact();
        } else {
          _groundingDone = true;
          HapticFeedback.mediumImpact();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              widget.onCompleteExercise('5-4-3-2-1 Sensory Grounding', 2);
            }
          });
        }
      }
    });
  }

  void _resetGrounding() {
    setState(() {
      _stageIdx = 0;
      _tappedInStage = 0;
      _groundingDone = false;
    });
  }

  void _toggleBodyScan() {
    if (_scanRunning) {
      _scanTimer?.cancel();
      setState(() => _scanRunning = false);
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _scanRunning = true);
    _scanTimer?.cancel();
    _scanTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_scanRunning) return;
      setState(() {
        _scanSecLeft--;
        if (_scanSecLeft <= 0) {
          if (_scanStepIdx + 1 < kBodyScanSteps.length) {
            _scanStepIdx++;
            _scanSecLeft = kBodyScanSteps[_scanStepIdx].seconds;
            HapticFeedback.selectionClick();
          } else {
            _scanTimer?.cancel();
            _scanRunning = false;
            _scanStepIdx = 0;
            _scanSecLeft = kBodyScanSteps.first.seconds;
            HapticFeedback.mediumImpact();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                widget.onCompleteExercise('60s Body Tension Drop', 1);
              }
            });
          }
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stage = _groundingStages[_stageIdx];
    final bodyStep = kBodyScanSteps[_scanStepIdx];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Bilateral EMDR Calm Tapping
        AreteCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.compare_arrows_rounded,
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bilateral Butterfly Calm Tapping',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (_bilateralBeats > 0)
                    Text(
                      '$_bilateralBeats/34',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Cross arms over chest & gently tap left–right shoulders following the pulse, or tap the alternating orbs with your thumbs to calm panic fast.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _BilateralPad(
                      label: 'LEFT',
                      active: _leftActive,
                      color: theme.colorScheme.primary,
                      onColor: theme.colorScheme.onPrimary,
                      onTap: () => _tapSideManual(true),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _BilateralPad(
                      label: 'RIGHT',
                      active: !_leftActive,
                      color: theme.colorScheme.secondary,
                      onColor: theme.colorScheme.onSecondary,
                      onTap: () => _tapSideManual(false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('bilateral_toggle_btn'),
                      onPressed: _toggleBilateral,
                      icon: Icon(
                        _bilateralRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(
                        _bilateralRunning
                            ? 'Pause Pulse'
                            : 'Start 30s Guided Pulse',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. 5-4-3-2-1 Sensory Sanctuary
        AreteCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.filter_5_rounded,
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '5-4-3-2-1 Panic & Spiral Grounding',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (_stageIdx > 0 || _groundingDone)
                    TextButton(
                      onPressed: _resetGrounding,
                      child: const Text('Restart'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (_groundingDone) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Grounded in the present. Your senses pulled your mind safely out of spiraling.',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ] else ...[
                Text(
                  'Step ${5 - _stageIdx}: ${stage.count} thing(s) you ${stage.sense}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  stage.prompt,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: List.generate(stage.count, (idx) {
                    final filled = idx < _tappedInStage;
                    return InkWell(
                      key: ValueKey('ground_orb_$idx'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: idx == _tappedInStage ? _tapGroundingOrb : null,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: filled
                              ? theme.colorScheme.primary
                              : theme.colorScheme.primaryContainer
                                  .withValues(alpha: 0.45),
                          border: Border.all(
                            color: theme.colorScheme.primary
                                .withValues(alpha: filled ? 1.0 : 0.45),
                            width: 1.6,
                          ),
                        ),
                        child: filled
                            ? Icon(
                                Icons.check_rounded,
                                color: theme.colorScheme.onPrimary,
                              )
                            : Text(
                                '${idx + 1}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                      ),
                    );
                  }),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. 60-Second Body Tension Drop
        AreteCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.accessibility_new_rounded,
                    color: theme.colorScheme.secondary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '60s Body Tension Drop',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${_scanStepIdx + 1}/${kBodyScanSteps.length} • ${_scanSecLeft}s',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value:
                      (_scanStepIdx + (1 - (_scanSecLeft / bodyStep.seconds))) /
                          kBodyScanSteps.length,
                  minHeight: 5,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                bodyStep.area,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                bodyStep.instruction,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      key: const ValueKey('body_scan_toggle_btn'),
                      onPressed: _toggleBodyScan,
                      icon: Icon(
                        _scanRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(
                        _scanRunning ? 'Pause Scan' : 'Start 60s Body Release',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Next Area',
                    icon: const Icon(Icons.skip_next_rounded),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _scanStepIdx =
                            (_scanStepIdx + 1) % kBodyScanSteps.length;
                        _scanSecLeft = kBodyScanSteps[_scanStepIdx].seconds;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BilateralPad extends StatelessWidget {
  const _BilateralPad({
    required this.label,
    required this.active,
    required this.color,
    required this.onColor,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color color;
  final Color onColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 82,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: active ? color : color.withValues(alpha: 0.10),
          border: Border.all(
            color: active ? color : color.withValues(alpha: 0.35),
            width: 1.5,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            color: active ? onColor : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Interactive Liquid Aurora Touch Sanctuary & Perspective Antidotes Deck.
class StressTouchSanctuaryTab extends StatefulWidget {
  const StressTouchSanctuaryTab({
    super.key,
    required this.onFeltLighter,
  });

  final VoidCallback onFeltLighter;

  @override
  State<StressTouchSanctuaryTab> createState() =>
      _StressTouchSanctuaryTabState();
}

class _StressTouchSanctuaryTabState extends State<StressTouchSanctuaryTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rippleCtrl;
  Offset? _touchLocal;
  bool _pressing = false;
  Timer? _hapticLoop;
  int _cardIdx = 0;

  @override
  void initState() {
    super.initState();
    _rippleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
  }

  @override
  void dispose() {
    _hapticLoop?.cancel();
    _rippleCtrl.dispose();
    super.dispose();
  }

  void _startCalmTouch(Offset localPos) {
    HapticFeedback.lightImpact();
    setState(() {
      _pressing = true;
      _touchLocal = localPos;
    });
    _rippleCtrl.repeat();
    _hapticLoop?.cancel();
    _hapticLoop = Timer.periodic(const Duration(milliseconds: 1600), (_) {
      if (_pressing) HapticFeedback.selectionClick();
    });
  }

  void _stopCalmTouch() {
    _hapticLoop?.cancel();
    _rippleCtrl.stop();
    if (mounted) {
      setState(() => _pressing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = kCalmPerspectiveCards[_cardIdx];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AreteCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.water_drop_outlined,
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Liquid Aurora Sanctuary',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'When words feel exhausting, press & glide your finger slowly across the aurora pool.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTapDown: (d) => _startCalmTouch(d.localPosition),
                onTapUp: (_) => _stopCalmTouch(),
                onTapCancel: _stopCalmTouch,
                onPanUpdate: (d) => setState(() => _touchLocal = d.localPosition),
                onPanEnd: (_) => _stopCalmTouch(),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    height: 210,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: AnimatedBuilder(
                      animation: _rippleCtrl,
                      builder: (context, _) {
                        return CustomPaint(
                          painter: AuroraTouchPainter(
                            progress: _rippleCtrl.value,
                            active: _pressing,
                            origin: _touchLocal,
                            primary: theme.colorScheme.primary,
                            secondary: theme.colorScheme.secondary,
                            tertiary: theme.colorScheme.tertiary,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _pressing
                                      ? Icons.spa_rounded
                                      : Icons.touch_app_rounded,
                                  size: 34,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(height: 8),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  child: Text(
                                    _pressing
                                        ? 'Slow ripples... let everything loosen'
                                        : 'Touch & glide here without thinking',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: widget.onFeltLighter,
                  child: const Text('Record Relief Check-In'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AreteCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.format_quote_rounded,
                    color: theme.colorScheme.secondary,
                    size: 22,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Quiet Mind Reminder (${_cardIdx + 1}/${kCalmPerspectiveCards.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Text(
                  message,
                  key: ValueKey(_cardIdx),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  key: const ValueKey('next_calm_thought_btn'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _cardIdx =
                          (_cardIdx + 1) % kCalmPerspectiveCards.length;
                    });
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Next Calming Thought'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
