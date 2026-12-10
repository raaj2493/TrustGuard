import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/widgets/arete_shimmer.dart';
import '../data/app_daily_limits_provider.dart';
import 'app_usage_limits_card.dart';
import '../../focus/presentation/widgets/custom_blocking_config_card.dart';

/// Prominent ReGain-inspired Live Screen Time & App Guard window shown right on
/// the Today (Home) screen, displaying real-time phone usage, top apps, quick
/// +/- limit controls, and 1-tap universal Android setup status.
class LiveScreenTimeDashboardCard extends ConsumerWidget {
  const LiveScreenTimeDashboardCard({super.key});

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(appDailyLimitsProvider);
    final notifier = ref.read(appDailyLimitsProvider.notifier);

    final visibleApps = state.apps
        .where((a) => a.usedSeconds > 0 || a.hasLimit)
        .take(5)
        .toList();

    return AreteSurface.frostedGlass(
      context: context,
      radius: 26,
      child: Container(
        key: const ValueKey('live_screen_time_home_window'),
        decoration: AreteSurface.cardDecoration(
          context,
          radius: 26,
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6.5,
                          height: 6.5,
                          decoration: const BoxDecoration(
                            color: Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Flexible(
                          child: Text(
                            'LIVE SCREEN TIME',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('home_regain_settings_btn'),
                tooltip: 'ReGain Guard & Auto-Limit Settings',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.tune_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                onPressed: () => showReGainSettingsSheet(context),
              ),
              IconButton(
                key: const ValueKey('home_screentime_refresh_btn'),
                tooltip: 'Sync Live Usage',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                onPressed: () => notifier.refresh(),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Big Total Screen Time + Sub-Metrics Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        state.isLoading && state.apps.isEmpty
                            ? 'Syncing…'
                            : state.formattedTotalTime,
                        key: const ValueKey('home_live_total_screentime'),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontSize:
                              state.isLoading && state.apps.isEmpty ? 26 : null,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1.0,
                          height: 1.05,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      state.isLoading && state.apps.isEmpty
                          ? 'Syncing live usage & app guard across your phone'
                          : (state.hasUsagePermission
                              ? 'Actual phone usage today (since 12:00 AM)'
                              : 'Enable Usage Access to display live phone screen time'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _MiniStatBadge(
                      icon: Icons.lock_open_rounded,
                      label: '${state.deviceUnlockCount} unlocks',
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 5),
                    _MiniStatBadge(
                      icon: Icons.shield_rounded,
                      label: state.blockedCount > 0
                          ? '${state.activeLimitsCount} limits • ${state.blockedCount} blocked'
                          : '${state.activeLimitsCount} apps limited',
                      color: state.blockedCount > 0
                          ? theme.colorScheme.error
                          : const Color(0xFF10B981),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Universal Android Permissions Banner (only shown AFTER initial scan completes)
          if (_isAndroid && !state.isLoading && state.needsSetupAttention) ...[
            const SizedBox(height: 14),
            _SetupChecklistBox(state: state, notifier: notifier),
          ],

          const SizedBox(height: 12),

          // ReGain Guard Quick Summary Strip
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => showReGainSettingsSheet(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: AreteSurface.innerTileDecoration(
                context,
                radius: 14,
                highlighted: true,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Ask-First: ${state.askBeforeOpenDefault ? "ON" : "OFF"} • Top Pill: ${state.topPillMode.toUpperCase()} • Emergency: ${state.maxEmergencyUsesPerDay}/day',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Edit',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Top Active & Limited Apps List
          Row(
            children: [
              Expanded(
                child: Text(
                  'Top Apps & Daily Limits',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Tap − / +',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (state.isLoading && visibleApps.isEmpty)
            const AreteGlassShimmerList(itemCount: 3, itemHeight: 46, compact: true)
          else if (visibleApps.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: AreteSurface.innerTileDecoration(context, radius: 14),
              child: Text(
                state.hasUsagePermission
                    ? 'No app usage recorded yet today. Tap "Manage All Apps" to customize limits.'
                    : 'Grant Usage Access above to see real-time app usage and auto-set limits.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            ...visibleApps.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              return _HomeTopAppRow(
                rank: idx + 1,
                item: item,
                iconBytes: state.iconsByPackage[item.packageName],
                isDark: isDark,
                onTap: () => showSetAppDailyLimitSheet(context, item),
                onDecrease: () => notifier.adjustLimit(item.packageName, -5),
                onIncrease: () => notifier.adjustLimit(item.packageName, 5),
              );
            }),

          const SizedBox(height: 10),

          // Bottom Action Buttons
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  key: const ValueKey('home_manage_all_limits_btn'),
                  onPressed: () => showAllAppsLimitsSheet(context),
                  icon: const Icon(Icons.apps_rounded, size: 17),
                  label: Text(
                    'All Apps (${state.apps.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('home_open_wellbeing_btn'),
                  onPressed: () => context.push('/more/wellbeing'),
                  icon: const Icon(Icons.insights_rounded, size: 17),
                  label: const Text(
                    'Full Stats',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}

class _MiniStatBadge extends StatelessWidget {
  const _MiniStatBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupChecklistBox extends StatelessWidget {
  const _SetupChecklistBox({
    required this.state,
    required this.notifier,
  });

  final AppDailyLimitsState state;
  final AppDailyLimitsNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AreteSurface.innerTileDecoration(
        context,
        radius: 16,
        accentColor: theme.colorScheme.primary,
        highlighted: true,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                state.isAccessibilityBinding
                    ? Icons.sync_rounded
                    : Icons.verified_user_outlined,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  state.isAccessibilityBinding &&
                          state.hasUsagePermission &&
                          state.isIgnoringBatteryOptimizations
                      ? 'Guard Service Connecting…'
                      : 'Complete Permissions for Automatic Protection',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (!state.hasUsagePermission)
                _SetupActionChip(
                  label: '1. Usage Access',
                  onTap: () => notifier.openUsageStatsSettings(),
                ),
              if (!state.isAccessibilityConnected)
                _SetupActionChip(
                  label: '2. Accessibility Guard',
                  onTap: () => notifier.openAccessibilitySettings(),
                ),
              if (!state.hasOverlayPermission)
                _SetupActionChip(
                  label: '3. Top Overlay',
                  onTap: () => notifier.requestOverlayPermission(),
                ),
              if (!state.isIgnoringBatteryOptimizations)
                _SetupActionChip(
                  label: '4. Unrestricted Battery',
                  onTap: () => notifier.requestIgnoreBatteryOptimizations(),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SetupActionChip extends StatelessWidget {
  const _SetupActionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ActionChip(
      visualDensity: VisualDensity.compact,
      avatar: Icon(
        Icons.open_in_new_rounded,
        size: 13,
        color: theme.colorScheme.error,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurface,
        ),
      ),
      onPressed: onTap,
    );
  }
}

class _HomeTopAppRow extends StatelessWidget {
  const _HomeTopAppRow({
    required this.rank,
    required this.item,
    required this.iconBytes,
    required this.isDark,
    required this.onTap,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int rank;
  final AppUsageLimitItem item;
  final Uint8List? iconBytes;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reached = item.isLimitReached;
    final hasLimit = item.hasLimit;

    final Color barColor = reached
        ? theme.colorScheme.error
        : (hasLimit ? theme.colorScheme.primary : theme.colorScheme.outline);

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: reached
                ? AreteSurface.innerTileDecoration(
                    context,
                    radius: 14,
                    accentColor: theme.colorScheme.error,
                    highlighted: true,
                  )
                : AreteSurface.innerTileDecoration(context, radius: 14),
            child: Row(
              children: [
                if (iconBytes != null && iconBytes!.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      iconBytes!,
                      width: 30,
                      height: 30,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  )
                else
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.appName.isNotEmpty
                          ? item.appName[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$rank. ${item.appName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasLimit
                            ? '${item.formattedUsedTime} / ${item.formattedLimitTime} • ${reached ? "Blocked" : "${item.remainingMinutes}m left"}'
                            : '${item.formattedUsedTime} today • Unlimited',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: reached
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (hasLimit) ...[
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: item.usageRatio,
                            minHeight: 3,
                            backgroundColor:
                                theme.colorScheme.outline.withValues(alpha: 0.18),
                            valueColor: AlwaysStoppedAnimation<Color>(barColor),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                _MiniStepButton(
                  icon: Icons.remove_rounded,
                  tooltip: 'Decrease limit by 5m',
                  onTap: onDecrease,
                ),
                const SizedBox(width: 4),
                _MiniStepButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Increase limit by 5m',
                  onTap: onIncrease,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniStepButton extends StatelessWidget {
  const _MiniStepButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: theme.colorScheme.primary),
        ),
      ),
    );
  }
}

Future<void> showReGainSettingsSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _ReGainSettingsSheet(),
  );
}

class _ReGainSettingsSheet extends ConsumerWidget {
  const _ReGainSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(appDailyLimitsProvider);
    final notifier = ref.read(appDailyLimitsProvider.notifier);

    return AreteSurface.sheetSurface(
      context: context,
      radius: 28,
      blurSigma: 24,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outline.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'ReGain Live Guard & App Limits',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Automatic daily limits, mindful session prompts, top live pill, pre-limit reminders, and emergency access.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),

            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Auto-Set Smart Limits for Apps',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Automatically limits social, video, games & other non-essential apps (you can adjust anytime)',
                style: TextStyle(fontSize: 12),
              ),
              value: state.autoLimitsEnabled,
              onChanged: (v) => notifier.updateReGainConfig(autoLimitsEnabled: v),
            ),

            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Ask "How long to use?" Before Opening',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Pick 2m / 5m / 10m / 20m sessions; locks and re-asks until daily limit finishes',
                style: TextStyle(fontSize: 12),
              ),
              value: state.askBeforeOpenDefault,
              onChanged: (v) =>
                  notifier.updateReGainConfig(askBeforeOpenDefault: v),
            ),

            if (state.askBeforeOpenDefault) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ask Before Opening For',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: const Text('Distraction Only'),
                          selected: state.askBeforeOpenScope == 'distraction',
                          onSelected: (_) => notifier.updateReGainConfig(
                            askBeforeOpenScope: 'distraction',
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Distraction & Neutral'),
                          selected:
                              state.askBeforeOpenScope == 'distraction_neutral',
                          onSelected: (_) => notifier.updateReGainConfig(
                            askBeforeOpenScope: 'distraction_neutral',
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('All Limited Apps'),
                          selected: state.askBeforeOpenScope == 'all',
                          onSelected: (_) => notifier.updateReGainConfig(
                            askBeforeOpenScope: 'all',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      state.askBeforeOpenScope == 'distraction'
                          ? 'Skips Productive & Neutral apps automatically.'
                          : state.askBeforeOpenScope == 'distraction_neutral'
                              ? 'Skips Productive apps automatically.'
                              : 'Prompts before opening any limited app.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Pre-Limit & Session Reminders',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Notifies you 5m and 1m before your daily limit or session runs out',
                style: TextStyle(fontSize: 12),
              ),
              value: state.preLimitRemindersEnabled,
              onChanged: (v) =>
                  notifier.updateReGainConfig(preLimitRemindersEnabled: v),
            ),

            const Divider(height: 20),
            Text(
              'Top Live Floating Usage Pill',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All Apps'),
                  selected: state.topPillMode == 'all',
                  onSelected: (_) =>
                      notifier.updateReGainConfig(topPillMode: 'all'),
                ),
                ChoiceChip(
                  label: const Text('Limited Apps Only'),
                  selected: state.topPillMode == 'limited',
                  onSelected: (_) =>
                      notifier.updateReGainConfig(topPillMode: 'limited'),
                ),
                ChoiceChip(
                  label: const Text('Off'),
                  selected: state.topPillMode == 'off',
                  onSelected: (_) =>
                      notifier.updateReGainConfig(topPillMode: 'off'),
                ),
              ],
            ),

            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Emergency Uses Per Day',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      Text(
                        'Shown when "The app is blocked" appears',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: state.maxEmergencyUsesPerDay > 0
                      ? () => notifier.updateReGainConfig(
                            maxEmergencyUsesPerDay:
                                state.maxEmergencyUsesPerDay - 1,
                          )
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text(
                  '${state.maxEmergencyUsesPerDay}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                IconButton(
                  onPressed: state.maxEmergencyUsesPerDay < 10
                      ? () => notifier.updateReGainConfig(
                            maxEmergencyUsesPerDay:
                                state.maxEmergencyUsesPerDay + 1,
                          )
                      : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Emergency Pass Duration',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [1, 2, 3, 5].map((mins) {
                return ChoiceChip(
                  label: Text('${mins}m'),
                  selected: state.emergencyDurationMinutes == mins,
                  onSelected: (_) =>
                      notifier.updateReGainConfig(emergencyDurationMinutes: mins),
                );
              }).toList(),
            ),

            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: state.isUpdating
                        ? null
                        : () => notifier.applySmartAutoLimits(overwrite: false),
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                    label: const Text('Limit Unset Apps'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: state.isUpdating
                        ? null
                        : () => notifier.applySmartAutoLimits(overwrite: true),
                    icon: const Icon(Icons.restart_alt_rounded, size: 16),
                    label: const Text('Reset Smart Defaults'),
                  ),
                ),
              ],
            ),

            const Divider(height: 24),
            const CustomBlockingConfigCard(compact: true),

            const Divider(height: 24),
            Text(
              'Universal Android Reliability Checklist',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            _PermissionStatusTile(
              title: 'Usage Access (Live Screen Time)',
              granted: state.hasUsagePermission,
              onTap: () => notifier.openUsageStatsSettings(),
            ),
            _PermissionStatusTile(
              title: 'Accessibility Service (Instant App Blocking)',
              granted: state.isAccessibilityConnected,
              onTap: () => notifier.openAccessibilitySettings(),
            ),
            _PermissionStatusTile(
              title: 'Display Over Other Apps (Floating Pill)',
              granted: state.hasOverlayPermission,
              onTap: () => notifier.requestOverlayPermission(),
            ),
            _PermissionStatusTile(
              title: 'Unrestricted Battery (Never Kill in Background)',
              granted: state.isIgnoringBatteryOptimizations,
              onTap: () => notifier.requestIgnoreBatteryOptimizations(),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: () => notifier.openOemBackgroundSettings(),
                icon: const Icon(Icons.phone_android_rounded, size: 16),
                label: const Text('Open Phone Autostart / Background Settings'),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _PermissionStatusTile extends StatelessWidget {
  const _PermissionStatusTile({
    required this.title,
    required this.granted,
    required this.onTap,
  });

  final String title;
  final bool granted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        granted ? Icons.check_circle_rounded : Icons.error_outline_rounded,
        color: granted ? const Color(0xFF10B981) : theme.colorScheme.error,
        size: 20,
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      trailing: TextButton(
        onPressed: onTap,
        child: Text(granted ? 'Active' : 'Enable'),
      ),
    );
  }
}
