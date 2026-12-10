import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/widgets/arete_check_circle.dart';
import '../../../core/widgets/arete_progress_bar.dart';
import '../data/goal_repository.dart';
import '../domain/goal_model.dart';
import '../domain/goal_subtask_model.dart';

/// Full-featured sheet for managing smaller tasks & milestones inside a Goal,
/// supporting 1 to 100+ subtasks with instant automatic percentage updates,
/// quick single-item or multi-line batch addition, filtering, editing, and deletion.
class GoalSubtasksSheet extends ConsumerStatefulWidget {
  final String goalId;
  final String initialGoalTitle;

  const GoalSubtasksSheet({
    super.key,
    required this.goalId,
    required this.initialGoalTitle,
  });

  static Future<void> show(
    BuildContext context, {
    required Goal goal,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GoalSubtasksSheet(
        goalId: goal.id,
        initialGoalTitle: goal.title,
      ),
    );
  }

  @override
  ConsumerState<GoalSubtasksSheet> createState() => _GoalSubtasksSheetState();
}

class _GoalSubtasksSheetState extends ConsumerState<GoalSubtasksSheet> {
  final TextEditingController _inputController = TextEditingController();
  String _filter = 'all'; // 'all', 'remaining', 'completed'
  bool _batchMode = false;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _submitNewSubtask() async {
    final raw = _inputController.text;
    if (raw.trim().isEmpty) return;

    final lines = raw
        .split('\n')
        .map((s) => s.replaceFirst(RegExp(r'^[-*•]\s*'), '').trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (lines.isEmpty) return;

    _inputController.clear();
    if (lines.length == 1) {
      await ref.read(goalsProvider.notifier).addSubtask(widget.goalId, lines.first);
    } else {
      await ref.read(goalsProvider.notifier).addSubtasksBatch(widget.goalId, lines);
    }
  }

  Future<void> _promptEditSubtask(GoalSubtask subtask) async {
    final editCtrl = TextEditingController(text: subtask.title);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Subtask'),
        content: TextField(
          controller: editCtrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Subtask title'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(editCtrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    editCtrl.dispose();
    if (updated != null && updated.trim().isNotEmpty) {
      await ref.read(goalsProvider.notifier).renameSubtask(subtask.id, updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final goals = ref.watch(goalsProvider).valueOrNull ?? const <Goal>[];
    final goal = goals.where((g) => g.id == widget.goalId).firstOrNull;

    final subtasks = goal?.subtasks ?? const <GoalSubtask>[];
    final total = subtasks.length;
    final done = subtasks.where((s) => s.isCompleted).length;
    final remaining = (total - done).clamp(0, 1 << 30);
    final ratio = total > 0 ? (done / total).clamp(0.0, 1.0) : 0.0;
    final percentStr = goal?.formattedProgressPercent(
          subtasksEnabled: true,
        ) ??
        '0%';

    final Color accentColor = (goal?.color != null)
        ? Color(int.parse(goal!.color!.replaceFirst('#', '0xFF')))
        : theme.colorScheme.primary;

    final filtered = switch (_filter) {
      'remaining' => subtasks.where((s) => !s.isCompleted).toList(),
      'completed' => subtasks.where((s) => s.isCompleted).toList(),
      _ => subtasks,
    };

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: AreteSurface.sheetSurface(
        context: context,
        radius: 28,
        blurSigma: 24,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outline.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Header + Live Auto-Calculated Percentage
                Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            goal?.title ?? widget.initialGoalTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '$done of $total completed • $remaining remaining',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      key: const ValueKey('goal_subtasks_sheet_percent'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        percentStr,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                AreteProgressBar(
                  progress: ratio,
                  color: accentColor,
                  height: 7,
                ),

                if (!settings.goalSubtasksEnabled) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: AreteSurface.innerTileDecoration(
                      context,
                      radius: 12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Goal Subtasks auto-tracking is currently paused. Enable to reflect subtask % on Goal cards.',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref
                              .read(appSettingsProvider.notifier)
                              .setGoalSubtasksEnabled(true),
                          child: const Text('Enable'),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // Quick Add / Batch Add Subtasks Input
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('goal_subtask_add_input'),
                        controller: _inputController,
                        minLines: 1,
                        maxLines: _batchMode ? 4 : 1,
                        textInputAction: _batchMode
                            ? TextInputAction.newline
                            : TextInputAction.done,
                        onSubmitted: _batchMode ? null : (_) => _submitNewSubtask(),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: _batchMode
                              ? 'Enter one subtask per line...'
                              : 'Add a smaller task or milestone...',
                          suffixIcon: IconButton(
                            tooltip: _batchMode
                                ? 'Single line mode'
                                : 'Multi-line batch add',
                            icon: Icon(
                              _batchMode
                                  ? Icons.short_text_rounded
                                  : Icons.playlist_add_rounded,
                              size: 19,
                            ),
                            onPressed: () =>
                                setState(() => _batchMode = !_batchMode),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('goal_subtask_submit_btn'),
                      onPressed: _submitNewSubtask,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(52, 46),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Icon(Icons.add_rounded, size: 20),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: Text('All ($total)'),
                        selected: _filter == 'all',
                        onSelected: (_) => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text('Remaining ($remaining)'),
                        selected: _filter == 'remaining',
                        onSelected: (_) =>
                            setState(() => _filter = 'remaining'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text('Completed ($done)'),
                        selected: _filter == 'completed',
                        onSelected: (_) =>
                            setState(() => _filter = 'completed'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // Subtasks List
                Flexible(
                  child: filtered.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: Text(
                              total == 0
                                  ? 'Break this goal into smaller actionable tasks above.'
                                  : 'No subtasks in this filter.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 6),
                          itemBuilder: (context, idx) {
                            final item = filtered[idx];
                            return Container(
                              key: ValueKey('goal_subtask_tile_${item.id}'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: AreteSurface.innerTileDecoration(
                                context,
                                radius: 13,
                                accentColor: accentColor,
                                highlighted: item.isCompleted,
                              ),
                              child: Row(
                                children: [
                                  AreteCheckCircle(
                                    isChecked: item.isCompleted,
                                    size: 21,
                                    onTap: () => ref
                                        .read(goalsProvider.notifier)
                                        .toggleSubtask(item.id),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => ref
                                          .read(goalsProvider.notifier)
                                          .toggleSubtask(item.id),
                                      child: Text(
                                        item.title,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          decoration: item.isCompleted
                                              ? TextDecoration.lineThrough
                                              : null,
                                          color: item.isCompleted
                                              ? theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.5)
                                              : theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Edit subtask',
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      size: 17,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                    onPressed: () => _promptEditSubtask(item),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Delete subtask',
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: theme.colorScheme.error,
                                    ),
                                    onPressed: () => ref
                                        .read(goalsProvider.notifier)
                                        .deleteSubtask(item.id),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
