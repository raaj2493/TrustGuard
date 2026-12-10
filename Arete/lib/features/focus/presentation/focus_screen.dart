import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/arete_button.dart';
import '../../../core/widgets/arete_card.dart';
import '../../../core/widgets/arete_progress_bar.dart';
import '../../goals/data/goal_repository.dart';
import '../../tasks/data/task_repository.dart';
import '../../today/presentation/widgets/daily_focus_goal_sheet.dart';
import '../data/focus_repository.dart';
import '../data/pip_service.dart';
import '../domain/focus_session_model.dart';
import 'focus_shield_controller.dart';
import 'focus_timer_controller.dart';
import 'ambient_soundscape_controller.dart';
import 'widgets/standby_zen_clock.dart';

class FocusScreen extends ConsumerWidget {
  const FocusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final timerState = ref.watch(focusTimerProvider);
    final timerController = ref.read(focusTimerProvider.notifier);
    final recentSessionsAsync = ref.watch(recentFocusSessionsProvider);
    final liveFocusSeconds = ref.watch(liveTodayFocusSecondsProvider);
    final tasks = ref.watch(todayTasksProvider);
    final goalsAsync = ref.watch(goalsProvider);
    final goals = goalsAsync.valueOrNull ?? const [];

    final isRunning = timerState.state == TimerState.running;
    final isPaused = timerState.state == TimerState.paused;

    if (isRunning && timerState.isUltraFocusSession) {
      final standbyPalette = StandByThemeColors.forPalette(
        settings.colorPalette,
      );
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: const Color(0xFF000000),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC160C10),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: standbyPalette.completeAccent.withValues(
                          alpha: 0.45,
                        ),
                        width: 0.9,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_rounded,
                          size: 13.5,
                          color: standbyPalette.completeAccent,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'ULTRA PRO MAX LOCK ACTIVE • PHONE LOCKED',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: Color(0xFFFCA5A5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: StandByZenClock(
                      key: const Key('ultra_focus_countdown_text'),
                      formattedTime: Formatters.formatSeconds(
                        timerState.remainingSeconds,
                      ),
                      colorPalette: settings.colorPalette,
                      isPaused: isPaused,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111114),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: standbyPalette.completeAccent.withValues(
                          alpha: 0.28,
                        ),
                      ),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        AreteButton(
                          key: const Key('focus_pause_button'),
                          label: 'Pause',
                          icon: Icons.pause,
                          variant: AreteButtonVariant.secondary,
                          onPressed: () async {
                            final shield = ref.read(focusShieldProvider);
                            if (shield.isShieldEnabled && shield.strictMode) {
                              final confirmed = await _confirmStrictExit(
                                context,
                              );
                              if (!confirmed) return;
                            }
                            await timerController.pause();
                          },
                        ),
                        AreteButton(
                          key: const Key('focus_running_reset_button'),
                          label: 'Reset',
                          icon: Icons.stop_circle_outlined,
                          variant: AreteButtonVariant.secondary,
                          onPressed: () async {
                            final confirmed = await _confirmResetSession(
                              context,
                            );
                            if (!confirmed) return;
                            await timerController.reset();
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AreteScreenCanvas.hasParentBackdropOf(context)
          ? Colors.transparent
          : null,
      appBar: AppBar(
        title: const Text('FOCUS TIMER'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Focus Options',
            icon: Icon(
              Icons.more_horiz_rounded,
              size: 22,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (value) {
              if (value == 'goal') {
                DailyFocusGoalSheet.show(
                  context,
                  currentGoalMinutes: settings.dailyFocusGoalMinutes,
                );
              } else if (value == 'toggle_goal_selector') {
                ref
                    .read(appSettingsProvider.notifier)
                    .setShowFocusGoalSelector(!settings.showFocusGoalSelector);
              } else if (value == 'pip') {
                ref.read(pipServiceProvider).enterPip();
              } else if (value == 'wellbeing') {
                context.push('/more/wellbeing');
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'goal',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.track_changes_rounded, size: 18),
                  title: Text('Daily Focus Goal'),
                ),
              ),
              CheckedPopupMenuItem<String>(
                value: 'toggle_goal_selector',
                checked: settings.showFocusGoalSelector,
                child: const Text('Show Focus Goal / Subject'),
              ),
              const PopupMenuItem(
                value: 'pip',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_in_picture_alt_rounded, size: 18),
                  title: Text('Float Focus Clock (PiP)'),
                ),
              ),
              const PopupMenuItem(
                value: 'wellbeing',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.timelapse_rounded, size: 18),
                  title: Text('Digital Wellbeing Stats'),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          if (!AreteScreenCanvas.hasParentBackdropOf(context))
            Positioned.fill(
              child: AreteCalmBackdrop(
                isDark: theme.brightness == Brightness.dark,
                seedOffset: 5,
              ),
            ),
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          // 1. Pomodoro Cycle Progression Indicator
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.3,
                  ),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'CYCLE ${(timerState.completedCycles % 4) + 1} OF 4',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  ...List.generate(4, (index) {
                    final isFilled = index < timerState.completedCycles;
                    final isCurrent = index == (timerState.completedCycles % 4);
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: isCurrent ? 10 : 8,
                        height: isCurrent ? 10 : 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isFilled
                              ? theme.colorScheme.primary
                              : (isCurrent
                                    ? theme.colorScheme.primary.withValues(
                                        alpha: 0.5,
                                      )
                                    : theme.colorScheme.outlineVariant
                                          .withValues(alpha: 0.4)),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          // 2. Session Mode Selector (Focus / Short Break / Long Break)
          Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildTypeChip(
                    context,
                    title: 'Focus',
                    type: FocusSessionType.focus,
                    currentType: timerState.sessionType,
                    onTap: isRunning
                        ? null
                        : () => timerController.selectSessionType(
                            FocusSessionType.focus,
                          ),
                  ),
                  const SizedBox(width: 8),
                  _buildTypeChip(
                    context,
                    title: 'Short Break',
                    type: FocusSessionType.shortBreak,
                    currentType: timerState.sessionType,
                    onTap: isRunning
                        ? null
                        : () => timerController.selectSessionType(
                            FocusSessionType.shortBreak,
                          ),
                  ),
                  const SizedBox(width: 8),
                  _buildTypeChip(
                    context,
                    title: 'Long Break',
                    type: FocusSessionType.longBreak,
                    currentType: timerState.sessionType,
                    onTap: isRunning
                        ? null
                        : () => timerController.selectSessionType(
                            FocusSessionType.longBreak,
                          ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 3. Quick Duration Presets & Custom Duration Button
          if (!isRunning)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildPresetChip(
                    context,
                    minutes: 15,
                    currentMinutes: (timerState.totalSeconds / 60).round(),
                    onTap: () => timerController.setCustomMinutes(15),
                  ),
                  const SizedBox(width: 6),
                  _buildPresetChip(
                    context,
                    minutes: 25,
                    currentMinutes: (timerState.totalSeconds / 60).round(),
                    onTap: () => timerController.setCustomMinutes(25),
                  ),
                  const SizedBox(width: 6),
                  _buildPresetChip(
                    context,
                    minutes: 45,
                    currentMinutes: (timerState.totalSeconds / 60).round(),
                    onTap: () => timerController.setCustomMinutes(45),
                  ),
                  const SizedBox(width: 6),
                  _buildPresetChip(
                    context,
                    minutes: 60,
                    currentMinutes: (timerState.totalSeconds / 60).round(),
                    onTap: () => timerController.setCustomMinutes(60),
                  ),
                  const SizedBox(width: 6),
                  _buildCustomChip(
                    context,
                    currentMinutes: (timerState.totalSeconds / 60).round(),
                    onTap: () => _showCustomDurationDialog(context, ref),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 24),

          // 4. Central Radial Countdown Ring Widget
          Center(
            child: Tooltip(
              message: (isRunning || isPaused)
                  ? 'Tap to expand Zen Mode'
                  : 'Tap to change duration',
              child: InkWell(
                borderRadius: BorderRadius.circular(140),
                onTap: (isRunning || isPaused)
                    ? timerController.openZenMode
                    : () => _showCustomDurationDialog(context, ref),
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: _FocusRingBreathingAura(
                    isRunning: isRunning,
                    child: AreteProgressRing(
                      progress: timerState
                          .remainingRatio, // Depletes clockwise as time counts down
                      size: 260,
                      strokeWidth: 16,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            Formatters.formatSeconds(
                              timerState.remainingSeconds,
                            ),
                            style: AppTypography.timerStyle(
                              enhanced: settings.enhancedTypographyUiEnabled,
                            ).copyWith(
                              color: theme.colorScheme.onSurface,
                              fontSize: 52,
                              fontWeight: settings.enhancedTypographyUiEnabled
                                  ? FontWeight.w500
                                  : FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              timerState.sessionType.displayName.toUpperCase(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                letterSpacing: 1.2,
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (!isRunning) ...[
                            const SizedBox(height: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.edit_outlined,
                                  size: 12,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Tap to customize',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.5),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            const SizedBox(height: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.fullscreen_rounded,
                                  size: 14,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Tap for Zen Mode',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11,
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 5. Step Adjustment Buttons (-5m / +5m)
          if (!isRunning) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () => timerController.adjustMinutes(-5),
                  child: const Text(
                    '-5m',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () => timerController.adjustMinutes(5),
                  child: const Text(
                    '+5m',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 20),

          // 6. Active / Paused Ultra Lock Status Banner & Primary Controls
          if ((isRunning || isPaused) &&
              (timerState.isUltraFocusSession ||
                  timerState.sessionType == FocusSessionType.focus)) ...[
            Center(
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: (isRunning && timerState.isUltraFocusSession
                          ? theme.colorScheme.error
                          : isPaused
                              ? const Color(0xFFF59E0B)
                              : theme.colorScheme.primary)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: (isRunning && timerState.isUltraFocusSession
                            ? theme.colorScheme.error
                            : isPaused
                                ? const Color(0xFFF59E0B)
                                : theme.colorScheme.primary)
                        .withValues(alpha: 0.38),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isRunning
                          ? (timerState.isUltraFocusSession
                              ? Icons.lock_rounded
                              : Icons.shield_rounded)
                          : Icons.lock_open_rounded,
                      size: 14,
                      color: isRunning && timerState.isUltraFocusSession
                          ? theme.colorScheme.error
                          : isPaused
                              ? const Color(0xFFF59E0B)
                              : theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        isRunning
                            ? (timerState.isUltraFocusSession
                                ? 'ULTRA PRO MAX LOCK ACTIVE • PHONE LOCKED'
                                : 'FOCUS SHIELD ACTIVE')
                            : (timerState.isUltraFocusSession
                                ? 'SESSION PAUSED • PHONE UNLOCKED'
                                : 'SESSION PAUSED • SHIELD SUSPENDED'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: isRunning && timerState.isUltraFocusSession
                              ? theme.colorScheme.error
                              : isPaused
                                  ? const Color(0xFFD97706)
                                  : theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Primary Timer Controls (Start / Pause / Resume / Reset / Skip)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              if (isRunning) ...[
                AreteButton(
                  key: const Key('focus_pause_button'),
                  label: 'Pause',
                  icon: Icons.pause,
                  variant: AreteButtonVariant.secondary,
                  onPressed: () async {
                    final shield = ref.read(focusShieldProvider);
                    if (shield.isShieldEnabled && shield.strictMode) {
                      final confirmed = await _confirmStrictExit(context);
                      if (!confirmed) return;
                    }
                    await timerController.pause();
                  },
                ),
                AreteButton(
                  key: const Key('focus_running_reset_button'),
                  label: 'Reset',
                  icon: Icons.stop_circle_outlined,
                  variant: AreteButtonVariant.secondary,
                  onPressed: () async {
                    final confirmed = await _confirmResetSession(context);
                    if (!confirmed) return;
                    await timerController.reset();
                  },
                ),
                AreteButton(
                  label: 'Skip',
                  icon: Icons.skip_next,
                  variant: AreteButtonVariant.ghost,
                  onPressed: () async {
                    final shield = ref.read(focusShieldProvider);
                    if (shield.isShieldEnabled && shield.strictMode) {
                      final confirmed = await _confirmStrictExit(context);
                      if (!confirmed) return;
                    }
                    await timerController.skip();
                  },
                ),
              ] else if (isPaused) ...[
                AreteButton(
                  key: const Key('focus_resume_button'),
                  label: 'Resume',
                  icon: Icons.play_arrow,
                  variant: AreteButtonVariant.primary,
                  onPressed: () => _handleResumeSession(context, ref),
                ),
                AreteButton(
                  key: const Key('focus_paused_reset_button'),
                  label: 'Reset',
                  icon: Icons.refresh,
                  variant: AreteButtonVariant.secondary,
                  onPressed: () async {
                    final confirmed = await _confirmResetSession(context);
                    if (!confirmed) return;
                    await timerController.reset();
                  },
                ),
              ] else ...[
                AreteButton(
                  key: const Key('focus_start_button'),
                  label: 'Start Session',
                  icon: Icons.play_arrow,
                  variant: AreteButtonVariant.primary,
                  onPressed: () => _handleStartSession(context, ref),
                ),
              ],
            ],
          ),

          const SizedBox(height: 12),

          // 7. Full-Screen Zen Mode Pill Button
          Center(
            child: TextButton.icon(
              onPressed: timerController.openZenMode,
              icon: const Icon(Icons.fullscreen_rounded, size: 20),
              label: const Text('Expand Zen Mode'),
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.primary,
                backgroundColor: theme.colorScheme.primaryContainer.withValues(
                  alpha: 0.35,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          ),

          // 6. Linked Task / Goal Selector (toggleable via ⋯ menu or close icon)
          if (settings.showFocusGoalSelector) ...[
            const SizedBox(height: 20),
            Builder(
            builder: (context) {
              final uniqueTasks = {
                for (final t in tasks) t.id: t,
              }.values.toList();

              String? dropdownValue;
              if (timerState.linkedTaskId != null &&
                  uniqueTasks.any((t) => t.id == timerState.linkedTaskId)) {
                dropdownValue = 'task:${timerState.linkedTaskId}';
              } else if (timerState.linkedGoalId != null &&
                  goals.any((g) => g.id == timerState.linkedGoalId)) {
                dropdownValue = 'goal:${timerState.linkedGoalId}';
              }

              return AreteCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      timerState.linkedGoalId != null
                          ? Icons.track_changes_rounded
                          : (timerState.linkedTaskId != null
                                ? Icons.check_circle_outline
                                : Icons.link),
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Focus Goal / Subject (Optional)',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => ref
                                    .read(appSettingsProvider.notifier)
                                    .setShowFocusGoalSelector(false),
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 15,
                                    color: theme.colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          DropdownButtonHideUnderline(
                            child: DropdownButton<String?>(
                              isDense: true,
                              isExpanded: true,
                              value: dropdownValue,
                              borderRadius: BorderRadius.circular(16),
                              dropdownColor: theme.colorScheme.surfaceContainer,
                              elevation: 6,
                              icon: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: theme.colorScheme.primary,
                              ),
                              hint: const Text(
                                'Set focus goal or link a task...',
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('General Focus (Unlinked)'),
                                ),
                                ...goals.map(
                                  (g) => DropdownMenuItem<String?>(
                                    value: 'goal:${g.id}',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.track_changes_rounded,
                                          size: 15,
                                          color: theme.colorScheme.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Goal: ${g.title}',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                ...uniqueTasks.map(
                                  (t) => DropdownMenuItem<String?>(
                                    value: 'task:${t.id}',
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.check_circle_outline,
                                          size: 15,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Task: ${t.title}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: isRunning
                                  ? null
                                  : (val) {
                                      if (val == null) {
                                        timerController.linkTask(
                                          taskId: null,
                                          goalId: null,
                                        );
                                      } else if (val.startsWith('goal:')) {
                                        timerController.linkTask(
                                          taskId: null,
                                          goalId: val.substring(5),
                                        );
                                      } else if (val.startsWith('task:')) {
                                        final tId = val.substring(5);
                                        final selectedTask = uniqueTasks
                                            .where((t) => t.id == tId)
                                            .firstOrNull;
                                        timerController.linkTask(
                                          taskId: tId,
                                          goalId: selectedTask?.goalId,
                                        );
                                      }
                                    },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          ],

          const SizedBox(height: 24),

          // 9. Today's Focus Overview with Daily Focus Goal
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Today’s Focus', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        DailyFocusGoalSheet.show(
                          context,
                          currentGoalMinutes: settings.dailyFocusGoalMinutes,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.track_changes_rounded,
                              size: 14,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Daily Goal: ${settings.dailyFocusGoalMinutes < 60 ? '${settings.dailyFocusGoalMinutes} min' : (settings.dailyFocusGoalMinutes % 60 == 0 ? '${settings.dailyFocusGoalMinutes ~/ 60} ${settings.dailyFocusGoalMinutes == 60 ? 'hr' : 'hrs'}' : '${(settings.dailyFocusGoalMinutes / 60).toStringAsFixed(1)} hrs')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              Icons.edit_outlined,
                              size: 11,
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                Formatters.formatDurationHuman(liveFocusSeconds),
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 8. Recent Session Log
          recentSessionsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error loading history: $e'),
            data: (sessions) {
              if (sessions.isEmpty) {
                return AreteCard(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: Text(
                      'No focus blocks logged yet today. Complete a session to start your record.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              return Column(
                children: sessions.take(5).map((session) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: AreteCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            session.sessionType == FocusSessionType.focus
                                ? Icons.timer
                                : Icons.coffee,
                            size: 20,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  session.taskTitle ??
                                      session.goalTitle ??
                                      session.sessionType.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  AppDateUtils.formatDateTime(
                                    session.startedAt,
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    Formatters.formatDurationHuman(
                                      session.completedSeconds,
                                    ),
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  if (!session.isCompleted) ...[
                                    const SizedBox(width: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme
                                            .colorScheme
                                            .surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'Partial',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: theme.colorScheme.onSurface
                                              .withValues(alpha: 0.65),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (session.shieldEnabled) ...[
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.shield,
                                      size: 12,
                                      color: theme.colorScheme.primary,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      session.interruptionsCount > 0
                                          ? '${session.interruptionsCount} blocked'
                                          : 'Shielded',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            fontSize: 10,
                                            color: theme.colorScheme.primary,
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),

          // Clearance for collapsible dock strip + floating pill nav bar
          SizedBox(height: 208 + MediaQuery.of(context).padding.bottom),
        ],
      ),
          // Collapsible Bottom Control Strip (Focus Shield + Strict/Ultra + Soundscapes)
          Positioned(
            left: 20,
            right: 20,
            bottom: 84 + MediaQuery.of(context).padding.bottom,
            child: _buildFocusControlsDockStrip(
              context,
              ref,
              isRunning: isRunning,
              isPaused: isPaused,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFocusControlsDockStrip(
    BuildContext context,
    WidgetRef ref, {
    required bool isRunning,
    required bool isPaused,
  }) {
    final theme = Theme.of(context);
    final shieldState = ref.watch(focusShieldProvider);
    final soundState = ref.watch(ambientSoundscapeProvider);

    final shieldText = shieldState.isShieldEnabled
        ? 'Shield: Active (${shieldState.selectedCount} apps)'
        : 'Shield: Off';

    final soundLabel = switch (soundState.activeSound) {
      'rain' => 'Rain',
      'forest' => 'Forest',
      'white_noise' => 'White Noise',
      'cafe' => 'Café',
      'custom' => soundState.customTrackName ?? 'Custom',
      _ => 'Rain',
    };
    final soundText = soundState.isPlaying ? 'Sound: $soundLabel' : 'Sound: Off';

    return GestureDetector(
      key: const Key('focus_controls_dock_strip'),
      onTap: () => _showFocusControlsSheet(
        context,
        isRunning: isRunning,
        isPaused: isPaused,
      ),
      child: AreteSurface.frostedGlass(
        context: context,
        radius: 18,
        blurSigma: 20,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: AreteSurface.cardDecoration(
            context,
            radius: 18,
            elevated: true,
            subtleAccentTint: shieldState.isShieldEnabled || soundState.isPlaying,
          ),
          child: Row(
            children: [
              Icon(
                shieldState.isShieldEnabled
                    ? Icons.shield_rounded
                    : Icons.shield_outlined,
                size: 16,
                color: shieldState.isShieldEnabled
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$shieldText  •  $soundText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.keyboard_arrow_up_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFocusControlsSheet(
    BuildContext context, {
    required bool isRunning,
    required bool isPaused,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
          ),
          child: DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.48,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            return AreteSurface.sheetSurface(
              context: sheetCtx,
              child: Consumer(
                builder: (ctx, sheetRef, _) {
                  final theme = Theme.of(ctx);
                  final shieldState = sheetRef.watch(focusShieldProvider);
                  final shieldController = sheetRef.read(
                    focusShieldProvider.notifier,
                  );

                  return Column(
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 12, 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Focus Shield & Soundscapes',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 20),
                              onPressed: () => Navigator.of(ctx).pop(),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                          children: [
                            // 1. Focus Shield Card
                            AreteCard(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.shield_outlined,
                                              size: 22,
                                              color: shieldState.isShieldEnabled
                                                  ? theme.colorScheme.primary
                                                  : theme.colorScheme.onSurface
                                                      .withValues(alpha: 0.5),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Focus Shield',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme
                                                        .titleSmall
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    shieldState.isShieldEnabled
                                                        ? (shieldState
                                                                .isAccessibilityGranted
                                                            ? '${shieldState.selectedCount} apps protected'
                                                            : 'Accessibility setup needed')
                                                        : 'App distraction blocker is off',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: theme
                                                              .colorScheme
                                                              .onSurface
                                                              .withValues(
                                                                alpha: 0.6,
                                                              ),
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Switch.adaptive(
                                        value: shieldState.isShieldEnabled,
                                        activeColor: theme.colorScheme.primary,
                                        onChanged:
                                            isRunning && shieldState.strictMode
                                            ? null
                                            : (val) => shieldController
                                                .toggleShieldEnabled(val),
                                      ),
                                    ],
                                  ),
                                  if (shieldState.isShieldEnabled) ...[
                                    const SizedBox(height: 12),
                                    Divider(
                                      height: 1,
                                      color: theme.colorScheme.outlineVariant
                                          .withValues(alpha: 0.4),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            shieldState.selectedCount == 0
                                                ? 'No apps selected yet'
                                                : '${shieldState.selectedCount} distracting apps blocked',
                                            style: theme.textTheme.bodyMedium,
                                          ),
                                        ),
                                        TextButton.icon(
                                          icon: const Icon(Icons.tune, size: 16),
                                          label: const Text('Manage Apps'),
                                          onPressed:
                                              isRunning &&
                                                  shieldState.strictMode
                                              ? null
                                              : () {
                                                  Navigator.of(ctx).pop();
                                                  context.push('/focus/apps');
                                                },
                                        ),
                                      ],
                                    ),
                                    if (!shieldState.isAccessibilityGranted) ...[
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: theme
                                              .colorScheme
                                              .errorContainer
                                              .withValues(alpha: 0.35),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.info_outline,
                                              size: 16,
                                              color: theme.colorScheme.error,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Accessibility permission required for blocking.',
                                                style: theme
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: theme
                                                          .colorScheme
                                                          .error,
                                                    ),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () => shieldController
                                                  .openAccessibilitySettings(),
                                              child: const Text('Enable'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.lock_clock_outlined,
                                              size: 16,
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.6),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Strict Mode',
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        Switch.adaptive(
                                          value: shieldState.strictMode,
                                          activeColor:
                                              theme.colorScheme.primary,
                                          onChanged: isRunning
                                              ? null
                                              : (val) => shieldController
                                                  .toggleStrictMode(val),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Divider(
                                    height: 1,
                                    color: theme.colorScheme.outlineVariant
                                        .withValues(alpha: 0.35),
                                  ),
                                  const SizedBox(height: 12),
                                  // Block Screen Overlay Customization
                                  Builder(
                                    builder: (context) {
                                      final appSettings = sheetRef
                                          .watch(appSettingsProvider);
                                      final appSettingsNotifier = sheetRef
                                          .read(appSettingsProvider.notifier);
                                      final cardOpacity = appSettings
                                          .blockCardOpacity
                                          .clamp(0.0, 1.0);
                                      final opacityPercent =
                                          (cardOpacity * 100).round();
                                      final textSizeSp = appSettings
                                          .blockTextSizeSp
                                          .clamp(12.0, 28.0);
                                      final isAbove =
                                          appSettings.blockTextPosition !=
                                              'below';

                                      Widget buildBadge(String text) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: theme
                                                .colorScheme.primaryContainer,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            text,
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: theme.colorScheme.primary,
                                            ),
                                          ),
                                        );
                                      }

                                      Widget buildPosChip(
                                        String label,
                                        bool selected,
                                        VoidCallback onTap,
                                      ) {
                                        return Expanded(
                                          child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            onTap: onTap,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 7,
                                              ),
                                              decoration: BoxDecoration(
                                                color: selected
                                                    ? theme.colorScheme
                                                        .primaryContainer
                                                    : theme
                                                        .colorScheme.onSurface
                                                        .withValues(
                                                            alpha: 0.05),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: selected
                                                      ? theme
                                                          .colorScheme.primary
                                                      : Colors.transparent,
                                                ),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  label,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: selected
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                    color: selected
                                                        ? theme
                                                            .colorScheme.primary
                                                        : theme.colorScheme
                                                            .onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }

                                      final sliderThemeData =
                                          SliderTheme.of(context).copyWith(
                                        trackHeight: 4,
                                        thumbShape: const RoundSliderThumbShape(
                                          enabledThumbRadius: 7,
                                        ),
                                        overlayShape:
                                            const RoundSliderOverlayShape(
                                          overlayRadius: 14,
                                        ),
                                        activeTrackColor:
                                            theme.colorScheme.primary,
                                        inactiveTrackColor: theme
                                            .colorScheme.primary
                                            .withValues(alpha: 0.18),
                                        thumbColor: theme.colorScheme.primary,
                                      );

                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.auto_awesome_outlined,
                                                size: 16,
                                                color: theme
                                                    .colorScheme.onSurface
                                                    .withValues(alpha: 0.65),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                'Block Screen Overlay',
                                                style: theme
                                                    .textTheme.bodyMedium
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),

                                          // 1. Custom Motivational Text Input
                                          TextFormField(
                                            initialValue:
                                                appSettings.blockCustomText,
                                            minLines: 1,
                                            maxLines: 3,
                                            textCapitalization:
                                                TextCapitalization.sentences,
                                            style: theme.textTheme.bodyMedium,
                                            decoration: InputDecoration(
                                              hintText:
                                                  'Lock in. Future you is watching.',
                                              labelText:
                                                  'Custom Motivational Text',
                                              isDense: true,
                                              filled: true,
                                              fillColor: theme
                                                  .colorScheme.onSurface
                                                  .withValues(alpha: 0.04),
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                borderSide: BorderSide(
                                                  color: theme.colorScheme
                                                      .outlineVariant
                                                      .withValues(alpha: 0.4),
                                                ),
                                              ),
                                              enabledBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                borderSide: BorderSide(
                                                  color: theme.colorScheme
                                                      .outlineVariant
                                                      .withValues(alpha: 0.4),
                                                ),
                                              ),
                                              focusedBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                borderSide: BorderSide(
                                                  color:
                                                      theme.colorScheme.primary,
                                                  width: 1.4,
                                                ),
                                              ),
                                            ),
                                            onChanged: appSettingsNotifier
                                                .setBlockCustomText,
                                          ),
                                          const SizedBox(height: 12),

                                          // 2. Text Position Toggle (Above / Below Timer)
                                          Text(
                                            'Text Position',
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                              color: theme.colorScheme
                                                  .onSurfaceVariant,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              buildPosChip(
                                                'Above Timer',
                                                isAbove,
                                                () => appSettingsNotifier
                                                    .setBlockTextPosition(
                                                  'above',
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              buildPosChip(
                                                'Below Timer',
                                                !isAbove,
                                                () => appSettingsNotifier
                                                    .setBlockTextPosition(
                                                  'below',
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),

                                          // 3. Custom Text Font Size Slider (12sp - 28sp)
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Custom Text Size',
                                                style: theme
                                                    .textTheme.labelMedium
                                                    ?.copyWith(
                                                  color: theme.colorScheme
                                                      .onSurfaceVariant,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              buildBadge(
                                                '${textSizeSp.round()}sp',
                                              ),
                                            ],
                                          ),
                                          SliderTheme(
                                            data: sliderThemeData,
                                            child: Slider(
                                              min: 12.0,
                                              max: 28.0,
                                              divisions: 16,
                                              value: textSizeSp,
                                              onChanged: appSettingsNotifier
                                                  .setBlockTextSizeSp,
                                            ),
                                          ),

                                          // 4. HUD Background Opacity Slider (0% - 100%)
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'HUD Background Opacity',
                                                style: theme
                                                    .textTheme.labelMedium
                                                    ?.copyWith(
                                                  color: theme.colorScheme
                                                      .onSurfaceVariant,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              buildBadge('$opacityPercent%'),
                                            ],
                                          ),
                                          SliderTheme(
                                            data: sliderThemeData,
                                            child: Slider(
                                              min: 0.0,
                                              max: 1.0,
                                              value: cardOpacity,
                                              onChanged: appSettingsNotifier
                                                  .setBlockCardOpacity,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // 2. Focus Soundscapes
                            _buildAmbientSoundscapesCard(ctx, sheetRef),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
          ),
        );
      },
    );
  }

  Widget _buildTypeChip(
    BuildContext context, {
    required String title,
    required FocusSessionType type,
    required FocusSessionType currentType,
    required VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final isSelected = type == currentType;

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.4,
                ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? theme.colorScheme.primary : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            color: isSelected
                ? theme.colorScheme.onPrimaryContainer
                : theme.colorScheme.onSurfaceVariant,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildPresetChip(
    BuildContext context, {
    required int minutes,
    required int currentMinutes,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isSelected = minutes == currentMinutes;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          '${minutes}m',
          style: theme.textTheme.labelMedium?.copyWith(
            color: isSelected
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSurfaceVariant,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildCustomChip(
    BuildContext context, {
    required int currentMinutes,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isPreset = [15, 25, 45, 60].contains(currentMinutes);

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: !isPreset
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.timer_outlined,
              size: 14,
              color: !isPreset
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.primary,
            ),
            const SizedBox(width: 4),
            Text(
              !isPreset ? 'Custom (${currentMinutes}m)' : 'Custom...',
              style: theme.textTheme.labelMedium?.copyWith(
                color: !isPreset
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: !isPreset ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAmbientSoundscapesCard(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final soundState = ref.watch(ambientSoundscapeProvider);
    final soundController = ref.read(ambientSoundscapeProvider.notifier);

    const soundOptions = [
      (type: 'rain', label: 'Rain', icon: Icons.water_drop_outlined),
      (type: 'forest', label: 'Forest', icon: Icons.park_outlined),
      (type: 'white_noise', label: 'White Noise', icon: Icons.graphic_eq_rounded),
      (type: 'cafe', label: 'Café', icon: Icons.local_cafe_outlined),
    ];

    return AreteCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: soundState.isPlaying
                      ? theme.colorScheme.primaryContainer
                      : theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  soundState.isPlaying
                      ? Icons.graphic_eq
                      : Icons.headphones_outlined,
                  size: 20,
                  color: soundState.isPlaying
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Focus Soundscapes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      soundState.isPlaying
                          ? 'Active background audio'
                          : 'Synthetic procedural ambient audio',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: () => soundController.togglePlay(),
                icon: Icon(
                  soundState.isPlaying
                      ? Icons.stop_rounded
                      : Icons.play_arrow_rounded,
                  color: soundState.isPlaying
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: soundState.isPlaying
                      ? theme.colorScheme.errorContainer.withValues(alpha: 0.4)
                      : theme.colorScheme.primaryContainer,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...soundOptions.map((opt) {
                final isSelected = soundState.activeSound == opt.type;
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => soundController.selectSoundscape(opt.type),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.colorScheme.primaryContainer
                          : theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? theme.colorScheme.primary
                            : Colors.transparent,
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          opt.icon,
                          size: 15,
                          color: isSelected
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          opt.label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? theme.colorScheme.onPrimaryContainer
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),

              // Custom Audio Track Option
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () async {
                  if (soundState.customTrackPath != null) {
                    soundController.selectSoundscape('custom');
                  } else {
                    final picked = await soundController.pickCustomAudioFile();
                    if (!picked && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('No audio file selected')),
                      );
                    }
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: soundState.isCustom
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerHighest.withValues(
                            alpha: 0.45,
                          ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: soundState.isCustom
                          ? theme.colorScheme.primary
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.music_note_rounded,
                        size: 15,
                        color: soundState.isCustom
                            ? theme.colorScheme.onPrimaryContainer
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        soundState.customTrackName != null
                            ? 'My Music'
                            : '+ Custom Music',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: soundState.isCustom
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: soundState.isCustom
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (soundState.isCustom && soundState.customTrackName != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.35,
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.4,
                  ),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.music_note_rounded,
                    size: 16,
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
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => soundController.pickCustomAudioFile(),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Change', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
          ],
          if (soundState.isPlaying) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.volume_down_rounded,
                  size: 18,
                  color: theme.colorScheme.outline,
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                    ),
                    child: Slider(
                      value: soundState.volume,
                      min: 0.0,
                      max: 1.0,
                      activeColor: theme.colorScheme.primary,
                      onChanged: (val) => soundController.setVolume(val),
                    ),
                  ),
                ),
                Icon(
                  Icons.volume_up_rounded,
                  size: 18,
                  color: theme.colorScheme.outline,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _showCustomDurationDialog(BuildContext context, WidgetRef ref) {
    final timerController = ref.read(focusTimerProvider.notifier);
    final currentTotalSec = ref.read(focusTimerProvider).totalSeconds;
    int selectedMinutes = (currentTotalSec / 60).round();
    final textController = TextEditingController(
      text: selectedMinutes.toString(),
    );

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            final theme = Theme.of(context);
            return AlertDialog(
              title: const Text('Set Focus Duration'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 8),
                    // Counter with - / + buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          icon: const Icon(Icons.remove),
                          onPressed: selectedMinutes > 1
                              ? () {
                                  setState(() {
                                    selectedMinutes = (selectedMinutes - 5)
                                        .clamp(1, 240);
                                    textController.text = selectedMinutes
                                        .toString();
                                  });
                                }
                              : null,
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 80,
                          child: TextField(
                            controller: textController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            decoration: const InputDecoration(
                              suffixText: 'm',
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 4,
                              ),
                              isDense: true,
                            ),
                            onChanged: (val) {
                              final parsed = int.tryParse(val);
                              if (parsed != null &&
                                  parsed >= 1 &&
                                  parsed <= 240) {
                                setState(() {
                                  selectedMinutes = parsed;
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        IconButton.filledTonal(
                          icon: const Icon(Icons.add),
                          onPressed: selectedMinutes < 240
                              ? () {
                                  setState(() {
                                    selectedMinutes = (selectedMinutes + 5)
                                        .clamp(1, 240);
                                    textController.text = selectedMinutes
                                        .toString();
                                  });
                                }
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Quick Presets',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [10, 15, 20, 25, 30, 45, 50, 60, 90, 120].map((
                        mins,
                      ) {
                        final isSelected = selectedMinutes == mins;
                        return ChoiceChip(
                          label: Text('${mins}m'),
                          selected: isSelected,
                          onSelected: (val) {
                            if (val) {
                              setState(() {
                                selectedMinutes = mins;
                                textController.text = mins.toString();
                              });
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final parsed =
                        int.tryParse(textController.text) ?? selectedMinutes;
                    timerController.setCustomMinutes(parsed.clamp(1, 240));
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Set Timer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<bool> _verifyAccessibilityForFocusLock(
    BuildContext context,
    WidgetRef ref, {
    required bool isResuming,
  }) async {
    final shieldState = ref.read(focusShieldProvider);
    final shieldController = ref.read(focusShieldProvider.notifier);
    final timerState = ref.read(focusTimerProvider);

    final needsShield =
        timerState.sessionType == FocusSessionType.focus &&
        ((shieldState.isShieldEnabled && shieldState.selectedPackages.isNotEmpty) ||
            shieldState.ultraFocusMode ||
            (isResuming && timerState.isUltraFocusSession));
    if (!needsShield) return true;

    if (!shieldState.isAccessibilityGranted && !shieldState.isDeviceOwner) {
      await showDialog<void>(
        context: context,
        builder: (ctx) {
          final theme = Theme.of(ctx);
          return AlertDialog(
            title: Row(
              children: [
                Icon(Icons.shield_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                const Text('Enable Focus Shield'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'To lock distracting apps and enforce Ultra Pro Max Focus, Areté requires Android Accessibility access.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  '• All checks run strictly on your device.\n• Press Emergency Pause or End Session anytime to unlock your phone.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  shieldController.openAccessibilitySettings();
                },
                child: const Text('Open Settings'),
              ),
            ],
          );
        },
      );
      return false;
    }

    await shieldController.checkPermission();
    if (!context.mounted) return false;
    final refreshed = ref.read(focusShieldProvider);
    if (!refreshed.isAccessibilityServiceConnected && !refreshed.isDeviceOwner) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Focus Shield is not running'),
          content: const Text(
            'Android has not connected Areté Focus Shield. Enable it in Accessibility settings, then return to start or resume your locked session.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                shieldController.openAccessibilitySettings();
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
      return false;
    }

    return true;
  }

  Future<void> _handleStartSession(BuildContext context, WidgetRef ref) async {
    final ready = await _verifyAccessibilityForFocusLock(
      context,
      ref,
      isResuming: false,
    );
    if (!ready || !context.mounted) return;

    final started = await ref.read(focusTimerProvider.notifier).start();
    if (!started && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Focus Shield could not start. Re-enable Areté Focus Shield in Accessibility settings and try again.',
          ),
        ),
      );
    }
  }

  Future<void> _handleResumeSession(BuildContext context, WidgetRef ref) async {
    final ready = await _verifyAccessibilityForFocusLock(
      context,
      ref,
      isResuming: true,
    );
    if (!ready || !context.mounted) return;

    final resumed = await ref.read(focusTimerProvider.notifier).resume();
    if (!resumed && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not reactivate Focus Shield. Check Accessibility settings and try again.',
          ),
        ),
      );
    }
  }

  Future<bool> _confirmResetSession(BuildContext context) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End & Reset Focus Session?'),
        content: const Text(
          'This will stop the countdown, immediately release all device restrictions, and reset the session timer.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Focusing'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('End & Reset'),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  Future<bool> _confirmStrictExit(BuildContext context) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Strict Mode Active'),
        content: const Text(
          'You committed to a deep focus session in Strict Mode. Are you sure you want to end or pause it early?',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay Focused'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Exit Early'),
          ),
        ],
      ),
    );
    return res ?? false;
  }
}

class _FocusRingBreathingAura extends StatefulWidget {
  final bool isRunning;
  final Widget child;

  const _FocusRingBreathingAura({required this.isRunning, required this.child});

  @override
  State<_FocusRingBreathingAura> createState() =>
      _FocusRingBreathingAuraState();
}

class _FocusRingBreathingAuraState extends State<_FocusRingBreathingAura>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );

    _opacityAnimation = Tween<double>(begin: 0.12, end: 0.35).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );

    if (widget.isRunning) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _FocusRingBreathingAura oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRunning && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isRunning && _controller.isAnimating) {
      _controller.stop();
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!widget.isRunning) return widget.child;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(
                  alpha: _opacityAnimation.value,
                ),
                blurRadius: 28 * _scaleAnimation.value,
                spreadRadius: 4 * (_scaleAnimation.value - 1.0) * 10,
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
