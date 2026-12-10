import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/widgets/arete_bottom_sheet.dart';
import '../data/goal_effort_repository.dart';
import '../domain/goal_effort_log.dart';

/// Glassmorphic optional Goal Effort & Daily Improvement Journal sheet.
/// Lets the user capture what they studied, practiced, or pushed hard on today
/// for a Goal (e.g. DSA / FAANG prep) or right after completing a Task.
class GoalEffortSheet extends ConsumerStatefulWidget {
  final String? goalId;
  final String? goalTitle;
  final String? taskId;
  final String? taskTitle;

  const GoalEffortSheet({
    super.key,
    this.goalId,
    this.goalTitle,
    this.taskId,
    this.taskTitle,
  });

  static Future<void> show(
    BuildContext context, {
    String? goalId,
    String? goalTitle,
    String? taskId,
    String? taskTitle,
  }) {
    final header = goalTitle != null
        ? 'Goal Effort • $goalTitle'
        : taskTitle != null
        ? 'Effort Note • $taskTitle'
        : 'Daily Effort & Progress';
    return AreteBottomSheet.show(
      context: context,
      title: header,
      child: GoalEffortSheet(
        goalId: goalId,
        goalTitle: goalTitle,
        taskId: taskId,
        taskTitle: taskTitle,
      ),
    );
  }

  @override
  ConsumerState<GoalEffortSheet> createState() => _GoalEffortSheetState();
}

class _GoalEffortSheetState extends ConsumerState<GoalEffortSheet> {
  static const List<String> _tags = [
    'Studied',
    'Practiced',
    'Improved',
    'Deep Work',
    'Milestone',
  ];

  static const List<String> _prompts = [
    'Solved practice problems',
    'Mastered weak concepts',
    'Revised & took notes',
    'Completed today’s target with focus',
  ];

  final TextEditingController _noteController = TextEditingController();
  String _selectedTag = 'Studied';
  bool _saving = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _saveEffort() async {
    final text = _noteController.text.trim();
    if (text.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(goalEffortLogsProvider.notifier)
          .addEffort(
            goalId: widget.goalId,
            taskId: widget.taskId,
            effortNote: text,
            categoryTag: _selectedTag,
          );
      _noteController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Effort note saved to your Goal Journal ✨'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final allLogs = ref.watch(goalEffortLogsProvider).valueOrNull ?? const [];
    final relevantLogs = widget.goalId != null
        ? allLogs.where((l) => l.goalId == widget.goalId).toList()
        : widget.taskId != null
        ? allLogs.where((l) => l.taskId == widget.taskId).toList()
        : allLogs;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.taskTitle != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: AreteSurface.cardDecoration(
              context,
              radius: 999,
              elevated: false,
              subtleAccentTint: true,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.task_alt_rounded,
                  size: 14,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Task: ${widget.taskTitle!}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        Text(
          'Optional: Capture what you worked hard on, learned, or improved today.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),

        // Tag Selector Chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _tags.map((tag) {
            final selected = _selectedTag == tag;
            return ChoiceChip(
              key: ValueKey('effort_tag_$tag'),
              label: Text(tag),
              selected: selected,
              onSelected: (_) => setState(() => _selectedTag = tag),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),

        // Quick Optional Prompt Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _prompts.map((prompt) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(prompt, style: const TextStyle(fontSize: 11)),
                  onPressed: () {
                    final cur = _noteController.text.trim();
                    _noteController.text = cur.isEmpty ? prompt : '$cur • $prompt';
                    _noteController.selection = TextSelection.fromPosition(
                      TextPosition(offset: _noteController.text.length),
                    );
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        TextField(
          key: const ValueKey('goal_effort_note_input'),
          controller: _noteController,
          maxLines: 3,
          minLines: 2,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText:
                'e.g., Solved 5 DP problems, revised sliding window, focused 90 mins...',
            filled: true,
            fillColor: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: isDark ? 0.35 : 0.45,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('save_goal_effort_button'),
                onPressed: _saving ? null : _saveEffort,
                icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                label: Text(_saving ? 'Saving...' : 'Save Effort Note'),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Skip / Done'),
            ),
          ],
        ),

        if (relevantLogs.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Effort & Improvement Log (${relevantLogs.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Newest first',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...relevantLogs.take(25).map(
            (log) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _EffortLogTile(
                log: log,
                onDelete: () => ref
                    .read(goalEffortLogsProvider.notifier)
                    .deleteEffort(log.id),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _EffortLogTile extends StatelessWidget {
  final GoalEffortLog log;
  final VoidCallback onDelete;

  const _EffortLogTile({
    required this.log,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AreteSurface.frostedGlass(
      context: context,
      radius: 16,
      blurSigma: 10,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: AreteSurface.cardDecoration(
          context,
          radius: 16,
          elevated: false,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: AreteSurface.iconSquircle(context, radius: 9),
              child: Icon(
                Icons.local_fire_department_rounded,
                size: 15,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer.withValues(
                            alpha: 0.75,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          log.categoryTag,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      Text(
                        log.relativeDateLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (log.taskTitle != null)
                        Text(
                          '• ${log.taskTitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    log.effortNote,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.38),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 17,
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
