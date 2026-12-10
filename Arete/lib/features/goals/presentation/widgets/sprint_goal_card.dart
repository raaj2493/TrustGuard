import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/arete_surface.dart';
import '../../../../core/widgets/arete_check_circle.dart';
import '../../../../core/widgets/arete_progress_bar.dart';
import '../../../focus/presentation/focus_timer_controller.dart';
import '../../../tasks/data/task_repository.dart';
import '../../data/goal_repository.dart';
import '../../domain/goal_model.dart';
import '../goal_form_sheet.dart';

/// Actionable, time-bound Sprint Goal card matching Warm Alabaster & Deep Botanical Sage.
class SprintGoalCard extends ConsumerStatefulWidget {
  final Goal goal;

  const SprintGoalCard({
    super.key,
    required this.goal,
  });

  @override
  ConsumerState<SprintGoalCard> createState() => _SprintGoalCardState();
}

class _SprintGoalCardState extends ConsumerState<SprintGoalCard> {
  bool _isExpanded = false;
  bool _showInlineAdd = false;
  final TextEditingController _inlineTaskCtrl = TextEditingController();
  final FocusNode _inlineFocusNode = FocusNode();

  @override
  void dispose() {
    _inlineTaskCtrl.dispose();
    _inlineFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submitInlineTask() async {
    final text = _inlineTaskCtrl.text.trim();
    if (text.isEmpty) return;
    _inlineTaskCtrl.clear();
    await ref.read(goalsProvider.notifier).addSubtask(widget.goal.id, text);
  }

  void _openInlineAdd() {
    setState(() {
      _isExpanded = true;
      _showInlineAdd = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inlineFocusNode.requestFocus();
    });
  }

  Future<void> _confirmDeleteGoal() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Goal?'),
        content: Text(
          'Delete "${widget.goal.title}" and its checklist? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(goalsProvider.notifier).deleteGoal(widget.goal.id);
      ref.invalidate(tasksProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final goal = widget.goal;

    final progress = goal.effectiveProgressRatio(subtasksEnabled: true);
    final percentInt = (progress * 100).round();
    final totalUnits = goal.effectiveTotalUnits(subtasksEnabled: true);
    final doneUnits = goal.effectiveCompletedUnits(subtasksEnabled: true);
    final pace = goal.computePace(subtasksEnabled: true);
    final daysLeft = goal.daysRemaining;

    final Color categoryColor = goal.color != null
        ? Color(int.parse(goal.color!.replaceFirst('#', '0xFF')))
        : cs.primary;

    // Deadline pill styling
    String? deadlineLabel;
    Color pillBg = cs.primaryContainer;
    Color pillFg = cs.primary;
    if (goal.isAchieved) {
      deadlineLabel = 'Achieved';
      pillBg = isDark ? const Color(0xFF1D352B) : const Color(0xFFE4EDE8);
      pillFg = isDark ? const Color(0xFF52B788) : const Color(0xFF1F4E3D);
    } else if (daysLeft != null) {
      if (daysLeft < 0) {
        deadlineLabel = 'Overdue';
        pillBg = isDark ? const Color(0xFF3B1D1D) : const Color(0xFFFEE2E2);
        pillFg = isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
      } else if (daysLeft == 0) {
        deadlineLabel = 'Due today';
        pillBg = isDark ? const Color(0xFF3A2A14) : const Color(0xFFFEF3C7);
        pillFg = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
      } else if (daysLeft <= 3) {
        deadlineLabel = '${daysLeft}d left';
        pillBg = isDark ? const Color(0xFF3A2A14) : const Color(0xFFFEF3C7);
        pillFg = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
      } else {
        deadlineLabel = '${daysLeft}d left';
        pillBg = isDark ? const Color(0xFF1D352B) : const Color(0xFFE4EDE8);
        pillFg = isDark ? const Color(0xFF52B788) : const Color(0xFF1F4E3D);
      }
    }

    // Pace insight color
    Color paceColor = cs.onSurfaceVariant;
    if (pace != null) {
      switch (pace.status) {
        case GoalPaceStatus.ahead:
        case GoalPaceStatus.completed:
          paceColor = isDark ? const Color(0xFF52B788) : const Color(0xFF1F4E3D);
        case GoalPaceStatus.behind:
          paceColor = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
        case GoalPaceStatus.overdue:
          paceColor = isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
        case GoalPaceStatus.onTrack:
          paceColor = cs.onSurfaceVariant;
      }
    }

    final focusPart = goal.formattedLoggedFocus;
    final String? paceLine = pace == null
        ? (focusPart.isNotEmpty ? focusPart : null)
        : (focusPart.isNotEmpty ? '${pace.summary} • $focusPart' : pace.summary);

    final hairline = isDark ? const Color(0xFF2B2F33) : const Color(0xFFEAEAE4);

    return Container(
      decoration: AreteSurface.cardDecoration(context, radius: 16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Header Row: Dot + Title (Barlow Condensed Bold 18sp) | Deadline Pill + Bold %
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: categoryColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        goal.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                          height: 1.15,
                        ),
                      ),
                    ),
                    if (deadlineLabel != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          deadlineLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: pillFg,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Text(
                      '$percentInt%',
                      key: ValueKey('goal_percent_${goal.id}'),
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: cs.primary,
                      ),
                    ),
                  ],
                ),

                if (goal.description != null &&
                    goal.description!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    goal.description!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                // 2. Progress Bar + Tasks Completed Count
                AreteProgressBar(
                  progress: progress,
                  height: 7,
                  color: cs.primary,
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        totalUnits > 0
                            ? '$doneUnits of $totalUnits tasks completed'
                            : 'No tasks yet • tap + Task to start',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    Icon(
                      _isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),

                // Smart Pace Micro-Insight
                if (paceLine != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    paceLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: paceColor,
                    ),
                  ),
                ],

                // 3. Inline Expandable Subtasks Checklist
                if (_isExpanded) ...[
                  const SizedBox(height: 12),
                  Divider(height: 1, thickness: 0.8, color: hairline),
                  const SizedBox(height: 8),
                  if (goal.subtasks.isEmpty && !_showInlineAdd)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        'Break this goal into actionable milestones.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ...goal.subtasks.map((sub) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          AreteCheckCircle(
                            key: ValueKey('goal_card_subtask_toggle_${sub.id}'),
                            isChecked: sub.isCompleted,
                            size: 20,
                            onTap: () async {
                              await ref
                                  .read(goalsProvider.notifier)
                                  .toggleSubtask(sub.id);
                              if (sub.isPinnedToToday) {
                                ref.invalidate(tasksProvider);
                              }
                            },
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              sub.title,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                decoration: sub.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: sub.isCompleted
                                    ? cs.onSurface.withValues(alpha: 0.45)
                                    : cs.onSurface,
                              ),
                            ),
                          ),
                          // Pin to Today toggle
                          Tooltip(
                            message: sub.isPinnedToToday
                                ? 'Pinned to Today'
                                : 'Pin to Today',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () async {
                                final pinned = await ref
                                    .read(goalsProvider.notifier)
                                    .togglePinSubtaskToToday(sub);
                                ref.invalidate(tasksProvider);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      duration: const Duration(seconds: 2),
                                      content: Text(
                                        pinned
                                            ? 'Pinned "${sub.title}" to Today'
                                            : 'Removed from Today',
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(
                                  sub.isPinnedToToday
                                      ? Icons.push_pin_rounded
                                      : Icons.push_pin_outlined,
                                  size: 16,
                                  color: sub.isPinnedToToday
                                      ? cs.primary
                                      : cs.onSurfaceVariant.withValues(
                                          alpha: 0.65,
                                        ),
                                ),
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () async {
                              await ref
                                  .read(goalsProvider.notifier)
                                  .deleteSubtask(sub.id);
                              if (sub.isPinnedToToday) {
                                ref.invalidate(tasksProvider);
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: cs.onSurfaceVariant.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  // Inline Add Subtask Row
                  if (_showInlineAdd) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _inlineTaskCtrl,
                            focusNode: _inlineFocusNode,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submitInlineTask(),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 13.5,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Add a task to this sprint...',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              filled: true,
                              fillColor: cs.onSurface.withValues(alpha: 0.04),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.filled(
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                            backgroundColor: cs.primary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          onPressed: _submitInlineTask,
                        ),
                      ],
                    ),
                  ],
                ],

                const SizedBox(height: 10),
                Divider(height: 1, thickness: 0.8, color: hairline),
                const SizedBox(height: 6),

                // 4. Clean Card Footer: [+ Task] on left | [▶ Focus] + [⋯] on right
                Row(
                  children: [
                    TextButton.icon(
                      key: ValueKey('goal_add_task_btn_${goal.id}'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text(
                        'Task',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: _openInlineAdd,
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 16),
                      label: const Text(
                        'Focus',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () {
                        ref.read(focusTimerProvider.notifier).linkTask(
                              taskId: null,
                              goalId: goal.id,
                            );
                        context.go('/focus');
                      },
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_horiz_rounded,
                        size: 19,
                        color: cs.onSurfaceVariant,
                      ),
                      padding: EdgeInsets.zero,
                      onSelected: (val) async {
                        if (val == 'edit') {
                          GoalFormSheet.show(context, goal: goal);
                        } else if (val == 'archive') {
                          await ref
                              .read(goalsProvider.notifier)
                              .setGoalArchived(goal.id, !goal.isAchieved);
                        } else if (val == 'delete') {
                          await _confirmDeleteGoal();
                        }
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit Goal'),
                        ),
                        PopupMenuItem(
                          value: 'archive',
                          child: Text(
                            goal.isAchieved
                                ? 'Move back to Active'
                                : 'Mark as Achieved',
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete Goal',
                            style: TextStyle(color: cs.error),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
