import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/arete_check_circle.dart';
import '../../../core/widgets/arete_confetti.dart';
import '../../../core/widgets/arete_empty_state.dart';
import '../../../core/widgets/arete_header_monogram.dart';
import '../../focus/data/focus_repository.dart';
import '../../focus/presentation/focus_timer_controller.dart';
import '../../goals/presentation/goal_effort_sheet.dart';
import '../../habits/data/habit_repository.dart';
import '../../habits/domain/habit_model.dart';
import '../../habits/presentation/habit_form_sheet.dart';
import '../../screentime/data/app_daily_limits_provider.dart';
import '../../screentime/data/screen_time_providers.dart';
import '../../screentime/domain/reel_analytics_model.dart';
import '../../screentime/presentation/screen_time_stats_card.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task_model.dart';
import '../../tasks/presentation/task_form_sheet.dart';
import '../../settings/presentation/data_backup_sheet.dart';
import '../../settings/presentation/prompt_generator_sheet.dart';
import '../../notifications/data/notification_providers.dart';
import '../../progress/data/consistency_matrix_provider.dart';
import '../../progress/domain/daily_consistency_model.dart';
import 'widgets/consistency_matrix_card.dart';
import 'widgets/daily_focus_goal_sheet.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> with WidgetsBindingObserver {
  final AreteConfettiController _confettiController = AreteConfettiController();
  final Set<String> _expandedTaskIds = {};
  late final PageController _carouselController;
  late final ScrollController _habitsScrollController;
  int _carouselIndex = 0;
  bool _notificationBannerDismissed = false;
  bool _hasNotificationPermission = true;

  @override
  void initState() {
    super.initState();
    _carouselController = PageController();
    _habitsScrollController = ScrollController();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkInitialNotificationAction();
      ref.read(notificationPreferencesProvider.notifier).processPendingShadeActions();
      _checkNotificationPermission();

      // Ensure active habits and tasks are synced to native background AlarmManager
      final notifPrefs = ref.read(notificationPreferencesProvider);
      ref.read(habitsProvider).whenData((habits) {
        ref.read(notificationServiceProvider).syncHabitsReminders(habits, notifPrefs);
      });
      ref.read(tasksProvider).whenData((tasks) {
        ref.read(notificationServiceProvider).syncTasksAlerts(tasks, notifPrefs);
      });

    });
  }

  @override
  void dispose() {
    _carouselController.dispose();
    _habitsScrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(notificationPreferencesProvider.notifier).processPendingShadeActions();
      ref.read(reelAnalyticsProvider.notifier).refresh(silent: true);
      ref.read(appDailyLimitsProvider.notifier).refresh(silent: true);
      _checkInitialNotificationAction();
      _refreshNotificationPermission();
    }
  }

  Future<void> _checkNotificationPermission() async {
    final notifService = ref.read(notificationServiceProvider);
    final granted = await notifService.isNotificationPermissionGranted();
    if (mounted) {
      setState(() {
        _hasNotificationPermission = granted;
      });
      if (!granted) {
        // Automatically request notification permission on first launch
        await notifService.requestNotificationPermission();
        if (mounted) {
          final afterCheck = await notifService.isNotificationPermissionGranted();
          setState(() {
            _hasNotificationPermission = afterCheck;
          });
        }
      }
    }
  }

  Future<void> _refreshNotificationPermission() async {
    final granted = await ref.read(notificationServiceProvider).isNotificationPermissionGranted();
    if (mounted && _hasNotificationPermission != granted) {
      setState(() {
        _hasNotificationPermission = granted;
      });
    }
  }

  Future<void> _checkInitialNotificationAction() async {
    final action = await ref.read(notificationServiceProvider).getInitialAction();
    if (action != null) {
      if (action['action'] == 'start_focus_session') {
        final duration = (action['durationMinutes'] as num?)?.toInt() ?? 25;
        if (mounted) {
          ref.read(focusTimerProvider.notifier).setCustomMinutes(duration);
          ref.read(focusTimerProvider.notifier).start();
          ref.read(focusTimerProvider.notifier).openZenMode();
          context.go('/focus');
        }
      } else if (action['action'] == 'open_focus_view') {
        if (mounted) {
          context.go('/focus');
        }
      } else if (action['action'] == 'open_motivation_view') {
        if (mounted) {
          context.go('/more');
          context.push('/more/motivation');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = DateTime.now();
    final headerDate = AppDateUtils.formatCompactHeaderDate(now);

    final settings = ref.watch(appSettingsProvider);
    final todayTasks = ref.watch(todayTasksProvider);
    final todayHabits = ref.watch(todayHabitsProvider);
    final liveFocusSeconds = ref.watch(liveTodayFocusSecondsProvider);
    final completedSessionsAsync = ref.watch(todayCompletedFocusSessionsProvider);
    final timerState = ref.watch(focusTimerProvider);
    final velocityStats = ref.watch(taskVelocityStatsProvider);
    final consistencySummaryAsync = ref.watch(consistencyMatrixProvider);

    const targetSessionsGoal = 3;
    final completedSessions = (completedSessionsAsync.valueOrNull ?? 0).clamp(0, targetSessionsGoal);
    final isTargetAchieved = completedSessions >= targetSessionsGoal;
    final totalFocusMinutes = liveFocusSeconds ~/ 60;

    final sessionStatusText = completedSessions == 0
        ? (totalFocusMinutes > 0
            ? 'Ready for session 1 • $totalFocusMinutes min focused today.'
            : 'Ready for session 1 • Keep your word, one step at a time.')
        : (completedSessions == 1
            ? '1 deep work block crushed ($totalFocusMinutes min) • Ready for session 2.'
            : (completedSessions == 2
                ? 'Great momentum ($totalFocusMinutes min)! 1 block left to hit daily target.'
                : 'Target achieved ($totalFocusMinutes min focused)! Outstanding consistency.'));

    final hasGlobalBackdrop = AreteScreenCanvas.hasParentBackdropOf(context);
    final isMovie = AreteSurface.isMovieGlass(context);

    final scaffoldContent = Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          toolbarHeight: 66,
          title: Row(
            children: [
              const AreteHeaderMonogram(size: 40, radius: 13),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headerDate.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Keep your word. One step at a time.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isMovie
                            ? theme.colorScheme.onSurface.withValues(alpha: 0.62)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'More Options',
              icon: Icon(
                Icons.more_horiz_rounded,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onSelected: (value) {
                if (value == 'customize_home') {
                  _showCustomizeHomeSheet(context);
                } else if (value == 'ai_setup') {
                  PromptGeneratorSheet.show(context);
                } else if (value == 'backup') {
                  DataBackupSheet.show(context);
                } else if (value == 'focus_goal') {
                  DailyFocusGoalSheet.show(
                    context,
                    currentGoalMinutes: settings.dailyFocusGoalMinutes,
                  );
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'customize_home',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.dashboard_customize_outlined, size: 18),
                    title: Text('Customize & Reorder Home'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'focus_goal',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.track_changes_rounded, size: 18),
                    title: Text('Daily Focus Goal'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'ai_setup',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.auto_awesome_rounded, size: 18),
                    title: Text('AI Prompt Setup'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'backup',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.backup_outlined, size: 18),
                    title: Text('Data Backup & Sync'),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(tasksProvider);
                ref.invalidate(habitsProvider);
                ref.invalidate(todayFocusSecondsProvider);
                ref.invalidate(todayCompletedFocusSessionsProvider);
                ref.invalidate(consistencyMatrixProvider);
                await ref.read(reelAnalyticsProvider.notifier).refresh();
                await ref.read(appDailyLimitsProvider.notifier).refresh();
              },
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                children: [
                  // Notification permission warning banner (if notifications are disabled)
                  if (!_hasNotificationPermission && !_notificationBannerDismissed) ...[
                    _buildNotificationPermissionBanner(context, isDark),
                    const SizedBox(height: 14),
                  ],

                  // Modular, user-customizable & reorderable Home cards
                  for (final cardId in settings.homeCardOrder) ...[
                    _buildHomeCardById(
                      cardId: cardId,
                      context: context,
                      isDark: isDark,
                      completedSessions: completedSessions,
                      targetSessionsGoal: targetSessionsGoal,
                      isTargetAchieved: isTargetAchieved,
                      sessionStatusText: sessionStatusText,
                      timerState: timerState,
                      settings: settings,
                      todayTasks: todayTasks,
                      todayHabits: todayHabits,
                      consistencySummary: consistencySummaryAsync.valueOrNull,
                      velocityStats: velocityStats,
                      totalFocusMinutes: totalFocusMinutes,
                      liveFocusSeconds: liveFocusSeconds,
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Quick Customize Home trigger at bottom
                  Center(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.onSurfaceVariant,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.dashboard_customize_outlined, size: 16),
                      label: const Text(
                        'Customize & Reorder Home Cards',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      onPressed: () => _showCustomizeHomeSheet(context),
                    ),
                  ),

                  // Bottom padding for the floating pill nav bar & calm breathing room
                  SizedBox(height: 156 + MediaQuery.of(context).padding.bottom),
                ],
              ),
            ),
    );

    return AreteConfettiOverlay(
      controller: _confettiController,
      child: hasGlobalBackdrop
          ? scaffoldContent
          : Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: theme.scaffoldBackgroundColor,
                    child: AreteCalmBackdrop(isDark: isDark, seedOffset: 0),
                  ),
                ),
                scaffoldContent,
              ],
            ),
    );
  }

  Widget _buildNotificationPermissionBanner(BuildContext context, bool isDark) {
    final notifService = ref.read(notificationServiceProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B2317) : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFFD97706).withValues(alpha: 0.4) : const Color(0xFFFDBA74),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF451A03) : const Color(0xFFFFEDD5),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.notifications_active_rounded, color: Color(0xFFD97706), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enable Notifications',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  'Get habit ritual alarms, task alerts, and live focus timer countdowns.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark ? Colors.white70 : const Color(0xFF78350F),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: () async {
              await notifService.requestNotificationPermission();
              await Future.delayed(const Duration(milliseconds: 300));
              final granted = await notifService.isNotificationPermissionGranted();
              if (!granted) {
                await notifService.openNotificationSettings();
              }
              _refreshNotificationPermission();
            },
            child: const Text('Enable', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            color: isDark ? Colors.white54 : Colors.grey,
            onPressed: () {
              setState(() {
                _notificationBannerDismissed = true;
              });
            },
          ),
        ],
      ),
    );
  }

  // --- 1. Summary Cards: Horizontal Carousel of Slidable Statistics Cards ---
  Widget _buildHeroSnapCarousel({
    required BuildContext context,
    required bool isDark,
    required int completedSessions,
    required int targetSessionsGoal,
    required bool isTargetAchieved,
    required String sessionStatusText,
    required FocusTimerState timerState,
    required AppSettings settings,
    required List<Habit> todayHabits,
    required ConsistencyMatrixSummary? consistencySummary,
    required TaskVelocityStats velocityStats,
    required int totalFocusMinutes,
    required int liveFocusSeconds,
  }) {
    final theme = Theme.of(context);
    ref.read(appDailyLimitsProvider);
    final activeIds = settings.heroCarouselCards
        .where((id) => _carouselCardCatalog.containsKey(id))
        .toList();
    final cardsToShow = activeIds.isNotEmpty
        ? activeIds
        : AppSettings.defaultHeroCarouselCards;
    final safeIndex = _carouselIndex.clamp(0, cardsToShow.length - 1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 256,
          child: PageView(
            key: ValueKey(cardsToShow.join(',')),
            controller: _carouselController,
            physics: const BouncingScrollPhysics(
              parent: PageScrollPhysics(),
            ),
            onPageChanged: (idx) {
              setState(() {
                _carouselIndex = idx;
              });
            },
            children: cardsToShow.map((id) {
              return switch (id) {
                'focus' => _buildDailyFocusTargetCard(
                    context: context,
                    isDark: isDark,
                    totalFocusMinutes: totalFocusMinutes,
                    liveFocusSeconds: liveFocusSeconds,
                    timerState: timerState,
                    settings: settings,
                    consistencySummary: consistencySummary,
                  ),
                'wellbeing' => const ScreenTimeStatsCard(compactCarousel: true),
                'habits' => _buildQuickDailyHabitsCard(
                    context: context,
                    isDark: isDark,
                    todayHabits: todayHabits,
                  ),
                'reels' => _buildCarouselReelsCard(context, isDark),
                'streak' => _buildCarouselStreakCard(
                    context,
                    isDark,
                    consistencySummary,
                    velocityStats,
                  ),
                _ => const SizedBox.shrink(),
              };
            }).toList(),
          ),
        ),

        const SizedBox(height: 10),

        // Dynamic Switcher Pills matching user's chosen horizontal carousel cards
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(cardsToShow.length, (index) {
              final isActive = safeIndex == index;
              final meta = _carouselCardCatalog[cardsToShow[index]]!;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: GestureDetector(
                  onTap: () {
                    _carouselController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                    );
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isActive
                          ? theme.colorScheme.primaryContainer.withValues(
                              alpha: isDark ? 0.85 : 0.94,
                            )
                          : theme.colorScheme.surface.withValues(
                              alpha: isDark ? 0.45 : 0.62,
                            ),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isActive
                            ? theme.colorScheme.primary.withValues(alpha: 0.35)
                            : Colors.white.withValues(alpha: isDark ? 0.12 : 0.45),
                        width: 0.7,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          meta.icon,
                          size: 13.5,
                          color: isActive
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          meta.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                            color: isActive
                                ? theme.colorScheme.onPrimaryContainer
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  // --- Card 1: Daily Focus Target (Simplified Single Continuous Circular Ring) ---
  Widget _buildDailyFocusTargetCard({
    required BuildContext context,
    required bool isDark,
    required int totalFocusMinutes,
    required int liveFocusSeconds,
    required FocusTimerState timerState,
    required AppSettings settings,
    required ConsistencyMatrixSummary? consistencySummary,
  }) {
    final theme = Theme.of(context);
    final activeMinutes = (timerState.totalSeconds / 60).round();
    final presets = settings.focusDurationPresets.isNotEmpty
        ? settings.focusDurationPresets
        : const [15, 25, 45, 60];
    final currentStreak = consistencySummary?.currentStreak ?? 0;
    final weeklyHours = consistencySummary?.weeklyFocusHours ?? 0.0;

    // Dynamic cumulative focus time vs daily goal from settings (defaults to 120m / 2.0 hrs)
    final dailyGoalMinutes = settings.dailyFocusGoalMinutes > 0
        ? settings.dailyFocusGoalMinutes
        : 120;
    final progress = dailyGoalMinutes > 0
        ? (liveFocusSeconds / (dailyGoalMinutes * 60)).clamp(0.0, 1.0)
        : 0.0;

    final goalDisplay = dailyGoalMinutes < 60
        ? '$dailyGoalMinutes min'
        : (dailyGoalMinutes % 60 == 0
            ? '${dailyGoalMinutes ~/ 60} ${dailyGoalMinutes == 60 ? 'hr' : 'hrs'}'
            : '${(dailyGoalMinutes / 60).toStringAsFixed(1)} hrs');

    // Large bold center time formatting (e.g., "45m" or "1.5h")
    final timeDisplay = totalFocusMinutes >= 60
        ? (totalFocusMinutes % 60 == 0
            ? '${totalFocusMinutes ~/ 60}h'
            : '${(totalFocusMinutes / 60).toStringAsFixed(1)}h')
        : '${totalFocusMinutes}m';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: AreteSurface.frostedGlass(
        context: context,
        radius: 16,
        child: Container(
          decoration: AreteSurface.cardDecoration(context, radius: 16),
          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Header Row: Title & Duration Preset Selector Chip
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => DailyFocusGoalSheet.show(context, currentGoalMinutes: dailyGoalMinutes),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6.5),
                            decoration: AreteSurface.iconSquircle(context, radius: 10),
                            child: Icon(
                              Icons.bolt_rounded,
                              size: 17,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Daily Focus Target',
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Tooltip(
                            message: 'Set Daily Focus Goal',
                            child: Icon(
                              Icons.tune_rounded,
                              size: 16,
                              color: theme.colorScheme.primary.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Preset duration chip (tappable to cycle presets)
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      if (timerState.state == TimerState.running) return;
                      final idx = presets.indexOf(activeMinutes);
                      final nextIndex = idx >= 0 ? (idx + 1) % presets.length : 0;
                      ref.read(focusTimerProvider.notifier).setCustomMinutes(presets[nextIndex]);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer.withValues(alpha: isDark ? 0.52 : 0.72),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: theme.colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.2),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            activeMinutes == 25 ? '25m Pomodoro' : '${activeMinutes}m Focus',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // Main Visual Anchor: Big Single Continuous Circular Progress Ring (Thick Stroke with Rounded Ends)
              Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    ref.read(focusTimerProvider.notifier).openZenMode();
                    context.go('/focus');
                  },
                  child: SizedBox(
                    width: 122,
                    height: 122,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(122, 122),
                          painter: _CircularFocusRingPainter(
                            progress: progress,
                            trackColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.35 : 0.5),
                            progressColor: theme.colorScheme.primary,
                            strokeWidth: 15.0,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              timeDisplay,
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontSize: 32,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                                color: theme.colorScheme.onSurface,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 1),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => DailyFocusGoalSheet.show(context, currentGoalMinutes: dailyGoalMinutes),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                child: Text(
                                  'Goal: $goalDisplay',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.1,
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.75)
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Compact inline streak & 7-day focus metrics
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        size: 13.5,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$currentStreak d streak',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          '•',
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                      Icon(
                        Icons.bolt_rounded,
                        size: 13.5,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${weeklyHours.toStringAsFixed(1)}h this week',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Clean Minimal Actions: High-contrast Pause/Resume & Reset buttons
              if (timerState.state == TimerState.running) ...[
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 36,
                        child: FilledButton.icon(
                          icon: const Icon(Icons.pause_rounded, size: 16),
                          label: Text(
                            'Pause (${Formatters.formatSeconds(timerState.remainingSeconds)})',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: theme.colorScheme.onPrimary,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          onPressed: () => ref.read(focusTimerProvider.notifier).pause(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 36,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          onPressed: () => ref.read(focusTimerProvider.notifier).reset(),
                          child: const Text('Reset', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (timerState.state == TimerState.paused) ...[
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 36,
                        child: FilledButton.icon(
                          icon: const Icon(Icons.play_arrow_rounded, size: 16),
                          label: Text(
                            'Resume (${Formatters.formatSeconds(timerState.remainingSeconds)})',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: theme.colorScheme.onPrimary,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          onPressed: () => ref.read(focusTimerProvider.notifier).resume(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 36,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          onPressed: () => ref.read(focusTimerProvider.notifier).reset(),
                          child: const Text('Reset', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Center(
                  child: SizedBox(
                    height: 36,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.play_arrow_rounded, size: 16),
                      label: const Text(
                        'Start Focus Session',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                          letterSpacing: -0.1,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: theme.colorScheme.onPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        elevation: 0,
                      ),
                      onPressed: () {
                        final timerController = ref.read(focusTimerProvider.notifier);
                        timerController.start();
                        timerController.openZenMode();
                        context.go('/focus');
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // --- Card 2: Quick Daily Habits Overview ---
  Widget _buildQuickDailyHabitsCard({
    required BuildContext context,
    required bool isDark,
    required List<Habit> todayHabits,
  }) {
    final theme = Theme.of(context);
    final completedCount = todayHabits.where((h) => h.isCompletedToday).length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: AreteSurface.frostedGlass(
        context: context,
        radius: 16,
        child: Container(
          decoration: AreteSurface.cardDecoration(context, radius: 16),
          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.repeat_rounded,
                        size: 18,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Daily Habits',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$completedCount/${todayHabits.length} Done',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => context.push('/more/habits'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    'View All',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Internally scrollable Habits List (keeps outer card strictly fixed-size)
          Expanded(
            child: todayHabits.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'No daily rituals configured yet.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextButton.icon(
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Add Habit', style: TextStyle(fontWeight: FontWeight.w700)),
                            onPressed: () => HabitFormSheet.show(context),
                          ),
                        ],
                      ),
                    ),
                  )
                : Scrollbar(
                    controller: _habitsScrollController,
                    thickness: 2.5,
                    radius: const Radius.circular(4),
                    child: ListView.builder(
                      controller: _habitsScrollController,
                      primary: false,
                      physics: const ClampingScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemCount: todayHabits.length,
                      itemBuilder: (context, index) {
                        final habit = todayHabits[index];
                        final isDone = habit.isCompletedToday;
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index == todayHabits.length - 1 ? 0.0 : 6.0,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4)
                                  : theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white10
                                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                                width: 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                AreteCheckCircle(
                                  isChecked: isDone,
                                  onTap: () {
                                    final willComplete = !habit.isCompletedToday;
                                    ref.read(habitsProvider.notifier).toggleHabitCompletion(habit.id);
                                    if (willComplete) {
                                      _confettiController.trigger();
                                    }
                                  },
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    habit.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      decoration: isDone ? TextDecoration.lineThrough : null,
                                      color: isDone
                                          ? theme.colorScheme.onSurface.withValues(alpha: 0.45)
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (habit.currentStreak > 0)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.local_fire_department_rounded,
                                        size: 13,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        '${habit.currentStreak}d',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  Text(
                                    'Ready',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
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

          const SizedBox(height: 8),

          // Footer row (fixed)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  todayHabits.length > 2
                      ? 'Scroll for all ${todayHabits.length} • Tap circle'
                      : 'Tap circle to complete ritual',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => HabitFormSheet.show(context),
                child: Text(
                  '+ Add Habit',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }

  // --- 2. Primary Middle Section: Today's Tasks (All Tasks) ---
  Widget _buildTodayActionItemsSection({
    required BuildContext context,
    required bool isDark,
    required List<Task> todayTasks,
    required TaskVelocityStats velocityStats,
  }) {
    final theme = Theme.of(context);
    final sortedTasks = [...todayTasks]
      ..sort((a, b) {
        if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
        if (a.isDailyTarget != b.isDailyTarget) return a.isDailyTarget ? -1 : 1;
        return 0;
      });
    final completedCount = sortedTasks.where((t) => t.isCompleted).length;
    final totalCount = sortedTasks.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    'Today’s Tasks',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      letterSpacing: -0.3,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$completedCount/$totalCount',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              style: IconButton.styleFrom(
                fixedSize: const Size(34, 34),
                minimumSize: const Size(34, 34),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 19),
              tooltip: 'Add Task',
              onPressed: () =>
                  TaskFormSheet.show(context, initialDailyTarget: true),
            ),
          ],
        ),

        const SizedBox(height: 10),

        if (sortedTasks.isEmpty)
          const AreteEmptyState(
            icon: Icons.spa_outlined,
            title: 'A Clean Slate',
            description: 'No pending tasks for today. Tap + to add what matters.',
          )
        else
          AreteSurface.frostedGlass(
            context: context,
            radius: 16,
            child: Container(
              decoration: AreteSurface.cardDecoration(
                context,
                radius: 16,
                elevated: false,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  children: List.generate(sortedTasks.length, (index) {
                    final task = sortedTasks[index];
                    final isLast = index == sortedTasks.length - 1;
                    final isExpanded = _expandedTaskIds.contains(task.id);
                    final dotColor = task.goalColor != null
                        ? Color(
                            int.tryParse(
                                  '0xFF${task.goalColor!.replaceAll("#", "")}',
                                ) ??
                                theme.colorScheme.primary.toARGB32(),
                          )
                        : theme.colorScheme.primary;
                    final friendlyDue =
                        AppDateUtils.formatFriendlyDueDate(task.dueDate);
                    final showDue =
                        friendlyDue.isNotEmpty && friendlyDue != 'Today';
                    final subtitleParts = <String>[
                      if (task.goalTitle != null && task.goalTitle!.isNotEmpty)
                        task.goalTitle!,
                      if (showDue) friendlyDue,
                    ];
                    final subtitleText = subtitleParts.join(' • ');
                    final isCarried =
                        task.isCarriedForwardForDate(AppDateUtils.todayIso) &&
                        !task.isCompleted;
                    final hasMeta = subtitleText.isNotEmpty || isCarried;
                    final dividerColor = isDark
                        ? const Color(0xFF2A2E31)
                        : const Color(0xFFEAEAE4);

                    return Column(
                      children: [
                        InkWell(
                          onTap: () {
                            setState(() {
                              if (isExpanded) {
                                _expandedTaskIds.remove(task.id);
                              } else {
                                _expandedTaskIds.add(task.id);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                AreteCheckCircle(
                                  isChecked: task.isCompleted,
                                  onTap: () {
                                    final willComplete = !task.isCompleted;
                                    ref
                                        .read(tasksProvider.notifier)
                                        .toggleTask(task.id);
                                    if (willComplete) {
                                      _confettiController.trigger();
                                      if (mounted) {
                                        final messenger =
                                            ScaffoldMessenger.maybeOf(context);
                                        messenger?.hideCurrentSnackBar();
                                        messenger?.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Completed "${task.title}" • Add effort note?',
                                            ),
                                            duration:
                                                const Duration(seconds: 4),
                                            action: SnackBarAction(
                                              label: 'Log Effort',
                                              onPressed: () =>
                                                  GoalEffortSheet.show(
                                                context,
                                                goalId: task.goalId,
                                                goalTitle: task.goalTitle,
                                                taskId: task.id,
                                                taskTitle: task.title,
                                              ),
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  size: 22,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      AnimatedDefaultTextStyle(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        style: theme.textTheme.bodyMedium!
                                            .copyWith(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: -0.2,
                                              decoration: task.isCompleted
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: task.isCompleted
                                                  ? theme.colorScheme.onSurface
                                                      .withValues(alpha: 0.45)
                                                  : theme.colorScheme.onSurface,
                                            ),
                                        child: Text(
                                          task.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (hasMeta) ...[
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            if (subtitleText.isNotEmpty) ...[
                                              Container(
                                                width: 6.5,
                                                height: 6.5,
                                                decoration: BoxDecoration(
                                                  color: dotColor,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  subtitleText,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        fontSize: 12,
                                                        color: theme
                                                            .colorScheme
                                                            .onSurfaceVariant,
                                                      ),
                                                ),
                                              ),
                                            ],
                                            if (isCarried) ...[
                                              if (subtitleText.isNotEmpty)
                                                const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: theme
                                                      .colorScheme
                                                      .primaryContainer,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                ),
                                                child: Text(
                                                  'Carried',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: theme
                                                        .colorScheme
                                                        .onPrimaryContainer,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (!task.isCompleted)
                                  IconButton(
                                    tooltip: 'Start Focus on Task',
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      Icons.play_arrow_rounded,
                                      size: 20,
                                      color: theme.colorScheme.primary,
                                    ),
                                    onPressed: () {
                                      ref
                                          .read(focusTimerProvider.notifier)
                                          .linkTask(
                                            taskId: task.id,
                                            goalId: task.goalId,
                                          );
                                      ref
                                          .read(focusTimerProvider.notifier)
                                          .start();
                                      context.go('/focus');
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (isExpanded)
                          Container(
                            padding: const EdgeInsets.only(
                              left: 50,
                              right: 16,
                              bottom: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (task.description != null &&
                                    task.description!.isNotEmpty) ...[
                                  Text(
                                    task.description!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.7),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                Row(
                                  children: [
                                    OutlinedButton.icon(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 14,
                                      ),
                                      label: const Text('Edit'),
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      onPressed: () => TaskFormSheet.show(
                                        context,
                                        task: task,
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                        color: Colors.redAccent,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => ref
                                          .read(tasksProvider.notifier)
                                          .deleteTask(task.id),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        if (!isLast)
                          Divider(
                            height: 0.8,
                            thickness: 0.8,
                            indent: 16,
                            endIndent: 16,
                            color: dividerColor,
                          ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ),
      ],
    );
  }

  static const _carouselCardCatalog =
      <String, ({String label, String title, IconData icon})>{
    'focus': (
      label: 'Focus',
      title: 'Daily Focus Target',
      icon: Icons.timer_outlined,
    ),
    'wellbeing': (
      label: 'Wellbeing',
      title: 'Digital Wellbeing',
      icon: Icons.timelapse_rounded,
    ),
    'habits': (
      label: 'Habits',
      title: 'Daily Habits',
      icon: Icons.spa_outlined,
    ),
    'reels': (
      label: 'Reels',
      title: 'Reels & Brain State',
      icon: Icons.movie_filter_outlined,
    ),
    'streak': (
      label: 'Streak',
      title: 'Streak & Velocity',
      icon: Icons.local_fire_department_rounded,
    ),
  };

  Widget _buildCarouselReelsCard(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final data =
        ref.watch(reelAnalyticsProvider).valueOrNull ?? const ReelAnalyticsData();
    final condition = data.brainCondition;
    final accent = condition.accentColor();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: AreteSurface.frostedGlass(
        context: context,
        radius: 16,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/more/reels'),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: AreteSurface.cardDecoration(context, radius: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6.5),
                          decoration: AreteSurface.iconSquircle(
                            context,
                            radius: 10,
                          ),
                          child: Icon(
                            Icons.movie_filter_outlined,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Reels & Brain State',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        condition.shortLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    BrainConditionVisualWidget(
                      reelCount: data.todayCount,
                      size: 74,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${data.todayCount} Reels',
                            style: theme.textTheme.displaySmall?.copyWith(
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${ReelAnalyticsData.formatDuration(data.todayWatchSeconds)} watched today',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      condition.label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Analytics →',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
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

  Widget _buildCarouselStreakCard(
    BuildContext context,
    bool isDark,
    ConsistencyMatrixSummary? summary,
    TaskVelocityStats velocityStats,
  ) {
    final theme = Theme.of(context);
    final streak = summary?.currentStreak ?? 0;
    final weeklyHours = summary?.weeklyFocusHours ?? 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: AreteSurface.frostedGlass(
        context: context,
        radius: 16,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: AreteSurface.cardDecoration(context, radius: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6.5),
                    decoration: AreteSurface.iconSquircle(context, radius: 10),
                    child: Icon(
                      Icons.local_fire_department_rounded,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Streak & Velocity',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: AreteSurface.innerTileDecoration(
                        context,
                        radius: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$streak d',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          Text(
                            'Current Streak',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: AreteSurface.innerTileDecoration(
                        context,
                        radius: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${weeklyHours.toStringAsFixed(1)}h',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Past 7 Days',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                '${(velocityStats.completionRate * 100).toInt()}% Task Velocity • ${velocityStats.completedToday}/${velocityStats.totalToday} cleared today',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _homeCardCatalog = <String, ({String title, String subtitle, IconData icon})>{
    'hero_summary': (
      title: 'Focus, Habits & Wellbeing Carousel',
      subtitle: 'Daily focus ring, quick habits & screen time switcher',
      icon: Icons.view_carousel_outlined,
    ),
    'today_tasks': (
      title: 'Today’s Tasks',
      subtitle: 'All tasks scheduled for today with quick focus',
      icon: Icons.check_circle_outline_rounded,
    ),
    'consistency_matrix': (
      title: '28-Day Consistency Matrix',
      subtitle: 'Activity heatmap across tasks, habits & focus',
      icon: Icons.grid_view_rounded,
    ),
    'quick_habits': (
      title: 'Daily Habits Checklist',
      subtitle: 'Standalone interactive habit rituals card',
      icon: Icons.repeat_rounded,
    ),
    'screen_time': (
      title: 'Screen Time Snapshot',
      subtitle: 'Total screen time, unlocks & top app today',
      icon: Icons.timelapse_rounded,
    ),
    'reels_brain': (
      title: 'Reels & Brain State',
      subtitle: 'Live Reels counter, watch time & brain health',
      icon: Icons.movie_filter_outlined,
    ),
    'focus_streak': (
      title: 'Focus Streak & Velocity',
      subtitle: 'Current streak, 7-day focus hours & task velocity',
      icon: Icons.local_fire_department_rounded,
    ),
  };

  Widget _buildHomeCardById({
    required String cardId,
    required BuildContext context,
    required bool isDark,
    required int completedSessions,
    required int targetSessionsGoal,
    required bool isTargetAchieved,
    required String sessionStatusText,
    required FocusTimerState timerState,
    required AppSettings settings,
    required List<Task> todayTasks,
    required List<Habit> todayHabits,
    required ConsistencyMatrixSummary? consistencySummary,
    required TaskVelocityStats velocityStats,
    required int totalFocusMinutes,
    required int liveFocusSeconds,
  }) {
    switch (cardId) {
      case 'hero_summary':
        return _buildHeroSnapCarousel(
          context: context,
          isDark: isDark,
          completedSessions: completedSessions,
          targetSessionsGoal: targetSessionsGoal,
          isTargetAchieved: isTargetAchieved,
          sessionStatusText: sessionStatusText,
          timerState: timerState,
          settings: settings,
          todayHabits: todayHabits,
          consistencySummary: consistencySummary,
          velocityStats: velocityStats,
          totalFocusMinutes: totalFocusMinutes,
          liveFocusSeconds: liveFocusSeconds,
        );
      case 'today_tasks':
        return _buildTodayActionItemsSection(
          context: context,
          isDark: isDark,
          todayTasks: todayTasks,
          velocityStats: velocityStats,
        );
      case 'consistency_matrix':
        return const ConsistencyMatrixCard();
      case 'quick_habits':
        return SizedBox(
          height: 244,
          child: _buildQuickDailyHabitsCard(
            context: context,
            isDark: isDark,
            todayHabits: todayHabits,
          ),
        );
      case 'screen_time':
        return const SizedBox(
          height: 244,
          child: ScreenTimeStatsCard(compactCarousel: true),
        );
      case 'reels_brain':
        return _buildCompactReelsCard(context, isDark);
      case 'focus_streak':
        return _buildCompactStreakCard(
          context,
          isDark,
          consistencySummary,
          velocityStats,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildCompactReelsCard(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final data =
        ref.watch(reelAnalyticsProvider).valueOrNull ?? const ReelAnalyticsData();
    final condition = data.brainCondition;
    final accent = condition.accentColor();

    return AreteSurface.frostedGlass(
      context: context,
      radius: 22,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => context.push('/more/reels'),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: AreteSurface.cardDecoration(context, radius: 22),
          child: Row(
            children: [
              BrainConditionVisualWidget(reelCount: data.todayCount, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${data.todayCount} Reels Today',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${condition.label} • ${ReelAnalyticsData.formatDuration(data.todayWatchSeconds)} watched',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactStreakCard(
    BuildContext context,
    bool isDark,
    ConsistencyMatrixSummary? summary,
    TaskVelocityStats velocityStats,
  ) {
    final theme = Theme.of(context);
    final streak = summary?.currentStreak ?? 0;
    final weeklyHours = summary?.weeklyFocusHours ?? 0.0;

    return AreteSurface.frostedGlass(
      context: context,
      radius: 22,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: AreteSurface.cardDecoration(context, radius: 22),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$streak Days',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  Text(
                    'Streak',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${weeklyHours.toStringAsFixed(1)}h',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '7d Focus',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${(velocityStats.completionRate * 100).toInt()}%',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Velocity',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCustomizeHomeSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            return AreteSurface.sheetSurface(
              context: sheetCtx,
              child: Consumer(
                builder: (ctx, sheetRef, _) {
                  final theme = Theme.of(ctx);
                  final sheetSettings = sheetRef.watch(appSettingsProvider);
                  final activeCarousel = [...sheetSettings.heroCarouselCards];
                  final availableCarousel = _carouselCardCatalog.keys
                      .where((id) => !activeCarousel.contains(id))
                      .toList();
                  final activeCards = [...sheetSettings.homeCardOrder];
                  final notifier = sheetRef.read(appSettingsProvider.notifier);
                  final availableCards = _homeCardCatalog.keys
                      .where((id) => !activeCards.contains(id))
                      .toList();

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
                        padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Customize Home',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  onPressed: () {
                                    notifier.setHeroCarouselCards(
                                      AppSettings.defaultHeroCarouselCards,
                                    );
                                    notifier.setHomeCardOrder(
                                      AppSettings.defaultHomeCardOrder,
                                    );
                                  },
                                  child: const Text(
                                    'Reset',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 20),
                                  onPressed: () => Navigator.of(ctx).pop(),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Drag handles to reorder horizontal carousel cards or home sections, and add/remove anytime.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                          children: [
                            // 1. Horizontal Carousel Cards (Add, Remove, Reorder)
                            Text(
                              'HORIZONTAL CAROUSEL CARDS (${activeCarousel.length})',
                              style: theme.textTheme.labelSmall?.copyWith(
                                letterSpacing: 1.1,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ReorderableListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: activeCarousel.length,
                              onReorder: (oldIndex, newIndex) {
                                final updated = [...activeCarousel];
                                if (newIndex > oldIndex) newIndex -= 1;
                                final item = updated.removeAt(oldIndex);
                                updated.insert(newIndex, item);
                                notifier.setHeroCarouselCards(updated);
                              },
                              itemBuilder: (_, idx) {
                                final id = activeCarousel[idx];
                                final meta = _carouselCardCatalog[id];
                                if (meta == null) {
                                  return SizedBox.shrink(key: ValueKey('c_$id'));
                                }
                                return Container(
                                  key: ValueKey('carousel_card_$id'),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: AreteSurface.innerTileDecoration(
                                    ctx,
                                    radius: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      ReorderableDragStartListener(
                                        index: idx,
                                        child: Icon(
                                          Icons.drag_handle_rounded,
                                          size: 20,
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Icon(
                                        meta.icon,
                                        size: 18,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          meta.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      if (activeCarousel.length > 1)
                                        IconButton(
                                          tooltip: 'Remove from Carousel',
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            Icons.remove_circle_outline_rounded,
                                            size: 19,
                                            color: theme.colorScheme.error,
                                          ),
                                          onPressed: () {
                                            final updated = [...activeCarousel]
                                              ..remove(id);
                                            notifier.setHeroCarouselCards(updated);
                                          },
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            if (availableCarousel.isNotEmpty) ...[
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: availableCarousel.map((id) {
                                  final meta = _carouselCardCatalog[id]!;
                                  return ActionChip(
                                    avatar: Icon(
                                      Icons.add_rounded,
                                      size: 16,
                                      color: theme.colorScheme.primary,
                                    ),
                                    label: Text(meta.title),
                                    onPressed: () {
                                      notifier.setHeroCarouselCards([
                                        ...activeCarousel,
                                        id,
                                      ]);
                                    },
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 8),
                            ],
                            const Divider(height: 24),

                            // 2. Vertical Home Sections
                            Text(
                              'HOME SCREEN SECTIONS (${activeCards.length})',
                              style: theme.textTheme.labelSmall?.copyWith(
                                letterSpacing: 1.1,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ReorderableListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: activeCards.length,
                              onReorder: (oldIndex, newIndex) {
                                final updated = [...activeCards];
                                if (newIndex > oldIndex) newIndex -= 1;
                                final item = updated.removeAt(oldIndex);
                                updated.insert(newIndex, item);
                                notifier.setHomeCardOrder(updated);
                              },
                              itemBuilder: (_, idx) {
                                final id = activeCards[idx];
                                final meta = _homeCardCatalog[id];
                                if (meta == null) {
                                  return SizedBox.shrink(key: ValueKey(id));
                                }
                                return Container(
                                  key: ValueKey('home_card_$id'),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: AreteSurface.innerTileDecoration(
                                    ctx,
                                    radius: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      ReorderableDragStartListener(
                                        index: idx,
                                        child: Icon(
                                          Icons.drag_handle_rounded,
                                          size: 20,
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Icon(
                                        meta.icon,
                                        size: 18,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              meta.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            Text(
                                              meta.subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    fontSize: 11,
                                                    color: theme
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (activeCards.length > 1)
                                        IconButton(
                                          tooltip: 'Remove from Home',
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            Icons.remove_circle_outline_rounded,
                                            size: 19,
                                            color: theme.colorScheme.error,
                                          ),
                                          onPressed: () {
                                            final updated = [...activeCards]
                                              ..remove(id);
                                            notifier.setHomeCardOrder(updated);
                                          },
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            if (availableCards.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                'ADD MORE CARDS',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...availableCards.map((id) {
                                final meta = _homeCardCatalog[id]!;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: AreteSurface.innerTileDecoration(
                                    ctx,
                                    radius: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        meta.icon,
                                        size: 18,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              meta.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            Text(
                                              meta.subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    fontSize: 11,
                                                    color: theme
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      FilledButton.tonalIcon(
                                        style: FilledButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.add_rounded,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Add',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        onPressed: () {
                                          notifier.setHomeCardOrder([
                                            ...activeCards,
                                            id,
                                          ]);
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}


/// Canvas painter for a single, continuous Material 3 circular progress ring
/// with soft ambient luminous aura and rounded cap ends.
class _CircularFocusRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  const _CircularFocusRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    // 1. Subtle inner serene glow halo
    canvas.drawCircle(
      center,
      radius * 0.88,
      Paint()
        ..color = progressColor.withValues(alpha: 0.06)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // 2. Smooth background track circle
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    // 3. Continuous active progress arc with soft glow & rounded cap ends
    if (progress > 0) {
      final glowPaint = Paint()
        ..color = progressColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 3
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

      final progressPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      if (progress >= 1.0) {
        canvas.drawCircle(center, radius, glowPaint);
        canvas.drawCircle(center, radius, progressPaint);
      } else {
        final sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);
        final rect = Rect.fromCircle(center: center, radius: radius);
        canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, glowPaint);
        canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, progressPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CircularFocusRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

