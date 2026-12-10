import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/arete_card.dart';
import '../data/stress_relief_provider.dart';
import 'stress_painters.dart';

/// Overthinking Relief Tab featuring:
/// 1) Animated Particle Thought Shredder ("Let It Go")
/// 2) 24-Hour Worry Vault & Control Circle ("Park It" vs "1 Tiny Step")
/// 3) 3-Step CBT Reality Check & Saved Calm Perspectives
class StressUnloopTab extends StatefulWidget {
  const StressUnloopTab({
    super.key,
    required this.state,
    required this.onShredThought,
    required this.onParkVault,
    required this.onReleaseVaultItem,
    required this.onSaveReframe,
    required this.onDeleteReframe,
  });

  final StressReliefState state;
  final Future<void> Function({String? triggerTag}) onShredThought;
  final Future<void> Function({
    required String thoughtText,
    required String triggerTag,
    required bool inControl,
    String nextTinyStep,
  }) onParkVault;
  final Future<void> Function(String id) onReleaseVaultItem;
  final Future<void> Function({
    required String worrySummary,
    required String compassionateReframe,
    required String horizonLabel,
    required bool inControl,
  }) onSaveReframe;
  final Future<void> Function(String id) onDeleteReframe;

  @override
  State<StressUnloopTab> createState() => _StressUnloopTabState();
}

class _StressUnloopTabState extends State<StressUnloopTab>
    with SingleTickerProviderStateMixin {
  final TextEditingController _worryController = TextEditingController();
  final TextEditingController _tinyStepController = TextEditingController();
  final TextEditingController _reframeController = TextEditingController();

  late final AnimationController _dissolveCtrl;
  String _selectedTrigger = 'Overthinking Loop';
  bool _shreddedJustNow = false;
  bool _inControl = false;
  String _horizon = '1 Year';

  @override
  void initState() {
    super.initState();
    _dissolveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void dispose() {
    _dissolveCtrl.dispose();
    _worryController.dispose();
    _tinyStepController.dispose();
    _reframeController.dispose();
    super.dispose();
  }

  Future<void> _releaseThought() async {
    if (_worryController.text.trim().isEmpty || _dissolveCtrl.isAnimating) {
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _shreddedJustNow = false);
    await _dissolveCtrl.forward(from: 0.0);
    await widget.onShredThought(triggerTag: _selectedTrigger);
    if (!mounted) return;
    _dissolveCtrl.reset();
    setState(() {
      _worryController.clear();
      _shreddedJustNow = true;
    });
  }

  Future<void> _parkInVault() async {
    final thought = _worryController.text.trim();
    if (thought.isEmpty) return;
    HapticFeedback.lightImpact();
    await widget.onParkVault(
      thoughtText: thought,
      triggerTag: _selectedTrigger,
      inControl: _inControl,
      nextTinyStep: _tinyStepController.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _worryController.clear();
      _tinyStepController.clear();
      _shreddedJustNow = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Parked safely in your 24h Worry Vault — your mind can rest now.',
        ),
      ),
    );
  }

  Future<void> _saveCbtReframe() async {
    final text = _reframeController.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.lightImpact();
    await widget.onSaveReframe(
      worrySummary: _worryController.text.trim(),
      compassionateReframe: text,
      horizonLabel: _horizon,
      inControl: _inControl,
    );
    if (!mounted) return;
    _reframeController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Calm perspective saved to your toolkit.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Particle Thought Shredder + Vault Park
        AreteCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.auto_fix_high_rounded,
                      color: theme.colorScheme.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Overthinking Dissolver & Vault',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Empty spinning thoughts out of your head: either dissolve them completely into calm air or lock them in your 24h Worry Vault.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: kStressTriggers.take(6).map((tag) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(tag, style: const TextStyle(fontSize: 11)),
                        selected: _selectedTrigger == tag,
                        onSelected: (_) =>
                            setState(() => _selectedTrigger = tag),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: kOverthinkingStarters.map((starter) {
                  return ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(starter, style: const TextStyle(fontSize: 11)),
                    onPressed: () {
                      setState(() {
                        _shreddedJustNow = false;
                        _worryController.text = starter;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              AnimatedBuilder(
                animation: _dissolveCtrl,
                builder: (context, child) {
                  final p = _dissolveCtrl.value;
                  return CustomPaint(
                    foregroundPainter: ThoughtDissolvePainter(
                      progress: p,
                      primary: theme.colorScheme.primary,
                      secondary: theme.colorScheme.secondary,
                    ),
                    child: Opacity(
                      opacity: (1.0 - p).clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, -18 * p),
                        child: Transform.scale(
                          scale: 1.0 - 0.14 * p,
                          child: child,
                        ),
                      ),
                    ),
                  );
                },
                child: TextField(
                  key: const ValueKey('worry_shredder_input'),
                  controller: _worryController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText:
                        'Type the thought looping in your head right now...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onChanged: (_) {
                    if (_shreddedJustNow) {
                      setState(() => _shreddedJustNow = false);
                    }
                  },
                ),
              ),
              const SizedBox(height: 10),
              if (_shreddedJustNow)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.spa_rounded, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Thought dissolved & logged. Drop your shoulders and take one slow breath.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('shred_thought_button'),
                      onPressed:
                          _dissolveCtrl.isAnimating ? null : _releaseThought,
                      icon: const Icon(Icons.air_rounded, size: 17),
                      label: Text(
                        _dissolveCtrl.isAnimating
                            ? 'Dissolving...'
                            : 'Dissolve Thought',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('park_worry_vault_btn'),
                      onPressed: _parkInVault,
                      icon: const Icon(Icons.lock_clock_outlined, size: 17),
                      label: const Text(
                        'Park 24h',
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

        // 2. Worry Vault Items (if any parked)
        if (widget.state.worryVault.isNotEmpty) ...[
          const SizedBox(height: 14),
          AreteCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      color: theme.colorScheme.secondary,
                      size: 19,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '24h Worry Vault (${widget.state.worryVault.length} parked)',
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
                  'Thoughts kept safely here so you don’t have to keep checking them.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                ...widget.state.worryVault.take(5).map((item) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.thoughtText,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${item.triggerTag} • ${item.isReadyForReview ? "Ready to review or let go" : "Locked safely for now"}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            widget.onReleaseVaultItem(item.id);
                          },
                          child: const Text('Let Go'),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),

        // 3. CBT Control Circle & Perspective Flip
        AreteCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.lightbulb_outline_rounded,
                    color: theme.colorScheme.secondary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '3-Step Overthinking Reality Check',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '1. Can I directly control this right now?',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Yes — Pick 1 tiny step'),
                    selected: _inControl,
                    onSelected: (_) => setState(() => _inControl = true),
                  ),
                  ChoiceChip(
                    label: const Text('No — Practice letting go'),
                    selected: !_inControl,
                    onSelected: (_) => setState(() => _inControl = false),
                  ),
                ],
              ),
              if (_inControl) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _tinyStepController,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'One 2-minute action (optional)...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                '2. Will this matter in...',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: ['Tomorrow', '1 Month', '1 Year'].map((h) {
                  return ChoiceChip(
                    label: Text(h),
                    selected: _horizon == h,
                    onSelected: (_) => setState(() => _horizon = h),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Text(
                '3. Kind, grounded truth to anchor yourself:',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const ValueKey('cbt_reframe_input'),
                controller: _reframeController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText:
                      'e.g. "I am doing my best today, and this moment will pass."',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _reframeController.text = _inControl
                              ? 'I only need one calm 2-minute step — I do not have to solve everything at once.'
                              : 'I cannot control everything right now, so I choose peace for the next ten minutes.';
                        });
                      },
                      child: const Text(
                        'Suggest Words',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonal(
                      key: const ValueKey('save_cbt_reframe_btn'),
                      onPressed: _saveCbtReframe,
                      child: const Text(
                        'Save Perspective',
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

        if (widget.state.reframes.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Saved Calm Perspectives',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          ...widget.state.reframes.take(5).map((entry) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AreteCard(
                borderRadius: 16,
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.compassionateReframe,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${entry.horizonLabel} • ${entry.inControl ? "Small Action" : "Letting Go"}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => widget.onDeleteReframe(entry.id),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
