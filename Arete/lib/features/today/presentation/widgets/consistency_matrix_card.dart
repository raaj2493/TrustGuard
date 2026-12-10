import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/arete_surface.dart';
import '../../../../core/widgets/arete_bottom_sheet.dart';
import '../../../progress/data/consistency_matrix_provider.dart';
import '../../../progress/domain/daily_consistency_model.dart';

class ConsistencyMatrixCard extends ConsumerWidget {
  const ConsistencyMatrixCard({super.key});

  static Color cellColorForLevel(
    BuildContext context,
    int level,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final primaryContainer = theme.colorScheme.primaryContainer;
    final surfaceContainer = theme.colorScheme.surfaceContainerHighest;

    switch (level) {
      case 4:
        return primary;
      case 3:
        return primary.withValues(alpha: isDark ? 0.78 : 0.82);
      case 2:
        return isDark ? primary.withValues(alpha: 0.48) : primaryContainer;
      case 1:
        return isDark
            ? primary.withValues(alpha: 0.25)
            : primaryContainer.withValues(alpha: 0.55);
      case 0:
      default:
        return surfaceContainer.withValues(alpha: isDark ? 0.35 : 0.55);
    }
  }

  static void showDayDetailsSheet(BuildContext context, DailyConsistency day) {
    final theme = Theme.of(context);
    final dateFormatted = DateFormat('EEEE, MMM d, y').format(day.date);

    AreteBottomSheet.show(
      context: context,
      title: 'Daily Momentum',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  dateFormatted,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  day.dayStatusBadge,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              children: [
                _buildMetricRowStatic(
                  icon: Icons.bolt_rounded,
                  iconColor: theme.colorScheme.secondary,
                  label: 'Deep Work Focused',
                  value: day.formattedFocusTime,
                  context: context,
                ),
                const Divider(height: 20),
                _buildMetricRowStatic(
                  icon: Icons.check_circle_rounded,
                  iconColor: theme.colorScheme.tertiary,
                  label: 'Tasks Completed',
                  value: '${day.tasksCompleted} done',
                  context: context,
                ),
                const Divider(height: 20),
                _buildMetricRowStatic(
                  icon: Icons.flag_rounded,
                  iconColor: theme.colorScheme.primary,
                  label: 'Goal Subtasks Done',
                  value: '${day.goalSubtasksCompleted} done',
                  context: context,
                ),
                const Divider(height: 20),
                _buildMetricRowStatic(
                  icon: Icons.repeat_rounded,
                  iconColor: theme.colorScheme.primary,
                  label: 'Habits Completed',
                  value: '${day.habitsCompleted} completed',
                  context: context,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              day.hasActivity
                  ? 'Consistent progress builds unstoppable momentum.'
                  : 'Rest and recovery fuel your next deep work sprint.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  static Widget _buildMetricRowStatic({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required BuildContext context,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final summaryAsync = ref.watch(consistencyMatrixProvider);

    return summaryAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (summary) {
        final streakLabel = summary.currentStreak > 0
            ? '🔥 ${summary.currentStreak}d Streak • ${summary.weeklyFocusHours}h This Week'
            : '⚡ ${summary.weeklyFocusHours}h This Week';

        return AreteSurface.frostedGlass(
          context: context,
          radius: 24,
          child: Container(
            decoration: AreteSurface.cardDecoration(context, radius: 24),
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 15.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.grid_view_rounded,
                              size: 15,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Consistency Matrix',
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondaryContainer
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          streakLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Column(
                  children: List.generate(2, (rowIndex) {
                    return Padding(
                      padding: EdgeInsets.only(bottom: rowIndex == 0 ? 4 : 0),
                      child: Row(
                        children: List.generate(14, (colIndex) {
                          final itemIndex = (rowIndex * 14) + colIndex;
                          if (itemIndex >= summary.days.length) {
                            return const Expanded(child: SizedBox());
                          }

                          final day = summary.days[itemIndex];
                          final cellColor = cellColorForLevel(
                            context,
                            day.intensityLevel,
                            isDark,
                          );
                          final isToday = day.isToday;

                          return Expanded(
                            child: AspectRatio(
                              aspectRatio: 1.0,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 1.5,
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(4),
                                  onTap: () => showDayDetailsSheet(context, day),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    decoration: BoxDecoration(
                                      color: cellColor,
                                      borderRadius: BorderRadius.circular(4),
                                      border: isToday
                                          ? Border.all(
                                              color: isDark
                                                  ? Colors.white
                                                  : theme.colorScheme.primary,
                                              width: 1.8,
                                            )
                                          : Border.all(
                                              color: isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.05,
                                                    )
                                                  : Colors.black.withValues(
                                                      alpha: 0.04,
                                                    ),
                                              width: 0.5,
                                            ),
                                      boxShadow: isToday
                                          ? [
                                              BoxShadow(
                                                color: (isDark
                                                        ? Colors.white
                                                        : theme
                                                              .colorScheme
                                                              .primary)
                                                    .withValues(alpha: 0.35),
                                                blurRadius: 4,
                                                offset: const Offset(0, 1),
                                              ),
                                            ]
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '28-day momentum • Tap day for details',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.45,
                          ),
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Low',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        _buildLegendBox(
                          cellColorForLevel(context, 0, isDark),
                          isDark,
                        ),
                        const SizedBox(width: 3),
                        _buildLegendBox(
                          cellColorForLevel(context, 2, isDark),
                          isDark,
                        ),
                        const SizedBox(width: 3),
                        _buildLegendBox(
                          cellColorForLevel(context, 3, isDark),
                          isDark,
                        ),
                        const SizedBox(width: 3),
                        _buildLegendBox(
                          cellColorForLevel(context, 4, isDark),
                          isDark,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Peak',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLegendBox(Color color, bool isDark) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2.5),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black12,
          width: 0.5,
        ),
      ),
    );
  }
}
