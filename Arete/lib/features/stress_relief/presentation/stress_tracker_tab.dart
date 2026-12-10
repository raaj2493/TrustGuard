import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/arete_card.dart';
import '../data/stress_relief_provider.dart';
import 'stress_painters.dart';

/// Complete Stress & Overthinking Tracker, 14-Day Dual-Curve Trends,
/// Trigger Breakdown, Best Relief Technique Insights & Persistent History Log.
class StressTrackerTab extends StatefulWidget {
  const StressTrackerTab({
    super.key,
    required this.state,
    required this.onOpenLogSheet,
    required this.onDeleteLog,
  });

  final StressReliefState state;
  final VoidCallback onOpenLogSheet;
  final Future<void> Function(String id) onDeleteLog;

  @override
  State<StressTrackerTab> createState() => _StressTrackerTabState();
}

class _StressTrackerTabState extends State<StressTrackerTab> {
  String _selectedTriggerFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = widget.state;
    final chartPoints = state.chart14Days;
    final triggerEntries = state.triggerCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final filteredLogs = _selectedTriggerFilter == 'All'
        ? state.logs
        : state.logs
            .where((l) => l.triggers.contains(_selectedTriggerFilter))
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Summary KPI Row + Log Now CTA
        AreteCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.insights_rounded,
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Stress & Overthinking Tracker',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    key: const ValueKey('tracker_add_log_btn'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    onPressed: widget.onOpenLogSheet,
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Log Check-In'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _KpiTile(
                      label: '7d Avg Stress',
                      value: '${state.averageStress7Days.toStringAsFixed(1)}/10',
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _KpiTile(
                      label: '7d Overthinking',
                      value:
                          '${state.averageOverthinking7Days.toStringAsFixed(1)}/10',
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _KpiTile(
                      label: 'Avg Relief Drop',
                      value: state.averageStressDrop > 0
                          ? '-${state.averageStressDrop.toStringAsFixed(1)}'
                          : '${state.logs.length} logs',
                      color: theme.colorScheme.tertiary,
                    ),
                  ),
                ],
              ),
              if (state.topTrigger != null ||
                  state.bestReliefTechnique != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (state.topTrigger != null)
                        Text(
                          'Most common trigger: ${state.topTrigger}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      if (state.bestReliefTechnique != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'What calms you most: ${state.bestReliefTechnique}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onPrimaryContainer
                                .withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Dual-Curve 14-Day Trend Chart
        AreteCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '14-Day Stress vs Overthinking Curve',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('copy_stress_summary_btn'),
                    tooltip: 'Copy Tracker Summary',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy_all_rounded, size: 19),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: state.buildShareableSummary()),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Stress & Overthinking tracker summary copied.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _LegendDot(
                    color: theme.colorScheme.primary,
                    label: 'Stress',
                  ),
                  const SizedBox(width: 14),
                  _LegendDot(
                    color: theme.colorScheme.secondary,
                    label: 'Overthinking',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 155,
                width: double.infinity,
                child: chartPoints.isEmpty
                    ? Center(
                        child: Text(
                          'Log check-ins or complete exercises to build your 14-day calm trend curve.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : CustomPaint(
                        painter: StressTrendChartPainter(
                          points: chartPoints,
                          stressColor: theme.colorScheme.primary,
                          overthinkingColor: theme.colorScheme.secondary,
                          gridColor: theme.colorScheme.outline,
                          labelColor: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Trigger Filter & Saved History Timeline
        AreteCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saved Check-Ins & History (${state.logs.length})',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: _selectedTriggerFilter == 'All',
                        onSelected: (_) =>
                            setState(() => _selectedTriggerFilter = 'All'),
                      ),
                    ),
                    ...triggerEntries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('${entry.key} (${entry.value})'),
                          selected: _selectedTriggerFilter == entry.key,
                          onSelected: (_) => setState(
                            () => _selectedTriggerFilter = entry.key,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (filteredLogs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'No check-ins recorded yet. Tap "Log Check-In" above to save how you feel.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                ...filteredLogs.take(25).map((log) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: theme.colorScheme.outline.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      log.formattedTime,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  if (log.techniqueUsed.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        '• ${log.techniqueUsed}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            theme.textTheme.labelSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                log.afterStressLevel != null
                                    ? 'Stress: ${log.stressLevel} → ${log.afterStressLevel}/10 • Overthinking: ${log.overthinkingLevel}/10'
                                    : 'Stress: ${log.stressLevel}/10 • Overthinking: ${log.overthinkingLevel}/10',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (log.triggers.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  children: log.triggers.map((t) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.12),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        t,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                              if (log.note.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(
                                  log.note,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete entry',
                          icon: const Icon(Icons.close_rounded, size: 17),
                          onPressed: () => widget.onDeleteLog(log.id),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}
