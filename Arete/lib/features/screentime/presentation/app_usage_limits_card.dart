import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/widgets/arete_shimmer.dart';
import '../data/app_daily_limits_provider.dart';
import 'live_screen_time_dashboard_card.dart';

/// Fixed-height (`244px` inside Today's snap carousel) scrollable card showing
/// per-app daily usage time and letting the user apply/edit/remove a daily
/// usage limit on any installed app.
class AppUsageLimitsCarouselCard extends ConsumerStatefulWidget {
  const AppUsageLimitsCarouselCard({super.key});

  @override
  ConsumerState<AppUsageLimitsCarouselCard> createState() =>
      _AppUsageLimitsCarouselCardState();
}

class _AppUsageLimitsCarouselCardState
    extends ConsumerState<AppUsageLimitsCarouselCard>
    with WidgetsBindingObserver {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.read(appDailyLimitsProvider.notifier).refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final limitsState = ref.watch(appDailyLimitsProvider);
    final notifier = ref.read(appDailyLimitsProvider.notifier);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: AreteSurface.frostedGlass(
        context: context,
        radius: 26,
        child: Container(
          decoration: AreteSurface.cardDecoration(context, radius: 26),
          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 14.0),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed Header
          Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'App Usage & Limits',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.12,
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        limitsState.isLoading && limitsState.apps.isEmpty
                            ? 'Syncing…'
                            : limitsState.formattedTotalTime,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (!limitsState.hasUsagePermission && !limitsState.isLoading)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    key: const ValueKey('app_limits_grant_access_chip'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => notifier.openUsageStatsSettings(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: theme.colorScheme.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'Grant Stats',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                ),
              InkWell(
                key: const ValueKey('app_limits_search_button'),
                borderRadius: BorderRadius.circular(999),
                onTap: () => showAllAppsLimitsSheet(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 12.5,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'Find',
                        style: TextStyle(
                          fontSize: 10.5,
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

          const SizedBox(height: 8),

          // Scrollable Body (Bounded inside 244px card height)
          Expanded(
            child: _buildBody(context, isDark, limitsState, notifier),
          ),

          const SizedBox(height: 8),

          // Fixed Footer
          Row(
            children: [
              Expanded(
                child: _buildFooterStatus(
                  theme: theme,
                  limitsState: limitsState,
                  notifier: notifier,
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                key: const ValueKey('app_limits_all_apps_footer_button'),
                onTap: () => showAllAppsLimitsSheet(context),
                child: Text(
                  'Set Any App',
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

  Widget _buildBody(
    BuildContext context,
    bool isDark,
    AppDailyLimitsState limitsState,
    AppDailyLimitsNotifier notifier,
  ) {
    final theme = Theme.of(context);

    if (limitsState.isLoading && limitsState.apps.isEmpty) {
      return const Center(
        child: AreteGlassShimmerList(
          itemCount: 3,
          itemHeight: 38,
          compact: true,
        ),
      );
    }

    if (limitsState.apps.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              limitsState.hasUsagePermission
                  ? 'No app usage recorded yet today'
                  : 'Grant Usage Access to see time in each app',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (!limitsState.hasUsagePermission)
                  ActionChip(
                    label: const Text(
                      'Usage Access',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () => notifier.openUsageStatsSettings(),
                  ),
                ActionChip(
                  label: const Text(
                    'Refresh',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => notifier.refresh(),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: limitsState.apps.length > 3,
      radius: const Radius.circular(8),
      child: ListView.builder(
        key: const ValueKey('app_usage_limits_scroll_list'),
        controller: _scrollController,
        padding: EdgeInsets.zero,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        itemCount: limitsState.apps.length,
        itemBuilder: (context, index) {
          final item = limitsState.apps[index];
          return _AppUsageLimitRowTile(
            item: item,
            iconBytes: limitsState.iconsByPackage[item.packageName],
            isDark: isDark,
            compact: true,
            onTap: () => showSetAppDailyLimitSheet(context, item),
          );
        },
      ),
    );
  }

  Widget _buildFooterStatus({
    required ThemeData theme,
    required AppDailyLimitsState limitsState,
    required AppDailyLimitsNotifier notifier,
  }) {
    if (limitsState.activeLimitsCount > 0 &&
        !limitsState.isAccessibilityConnected) {
      return InkWell(
        onTap: () => notifier.openAccessibilitySettings(),
        child: Text(
          'Enable Accessibility to enforce ${limitsState.activeLimitsCount} limit(s)',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.error,
          ),
        ),
      );
    }

    if (!limitsState.hasUsagePermission) {
      return InkWell(
        onTap: () => notifier.openUsageStatsSettings(),
        child: Text(
          'Scroll ${limitsState.apps.length} apps • Tap Grant Stats for OS history',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      );
    }

    return Text(
      '${limitsState.apps.length} apps • ${limitsState.activeLimitsCount} limited • Tap any app',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
      ),
    );
  }
}

class _AppUsageLimitRowTile extends StatelessWidget {
  const _AppUsageLimitRowTile({
    required this.item,
    required this.iconBytes,
    required this.isDark,
    required this.onTap,
    this.compact = false,
    this.onToggleGuard,
  });

  final AppUsageLimitItem item;
  final Uint8List? iconBytes;
  final bool isDark;
  final VoidCallback onTap;
  final bool compact;
  final ValueChanged<bool>? onToggleGuard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reached = item.isLimitReached;
    final hasLimit = item.hasLimit;

    final Color badgeBg = reached
        ? theme.colorScheme.error
        : (hasLimit
              ? theme.colorScheme.primary.withValues(alpha: 0.15)
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: isDark ? 0.7 : 0.9,
                ));
    final Color badgeFg = reached
        ? theme.colorScheme.onError
        : (hasLimit
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant);

    final String limitBadgeText = reached
        ? 'Blocked • ${item.formattedLimitTime}'
        : (hasLimit ? '${item.formattedLimitTime} limit' : 'Set limit');

    final iconSize = compact ? 26.0 : 34.0;

    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 6.0 : 8.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('app_limit_row_${item.packageName}'),
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10.0 : 12.0,
              vertical: compact ? 6.5 : 10.0,
            ),
            decoration: AreteSurface.innerTileDecoration(
              context,
              radius: 13,
              accentColor: reached
                  ? theme.colorScheme.error
                  : theme.colorScheme.primary,
              highlighted: reached || hasLimit,
            ),
            child: Row(
              children: [
                AppIconBadge(
                  appName: item.appName,
                  packageName: item.packageName,
                  iconBytes: iconBytes,
                  size: iconSize,
                  theme: theme,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 12.5 : 14.0,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        hasLimit
                            ? 'Used ${item.formattedUsedTime} • ${reached ? 'Limit reached' : '${item.remainingMinutes}m left'}'
                            : 'Used today: ${item.formattedUsedTime}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 10.5 : 12.0,
                          fontWeight: FontWeight.w500,
                          color: reached
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurface.withValues(
                                  alpha: 0.65,
                                ),
                        ),
                      ),
                      if (hasLimit) ...[
                        const SizedBox(height: 3.5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: item.usageRatio,
                            minHeight: 2.5,
                            backgroundColor: theme.colorScheme.outline
                                .withValues(alpha: 0.18),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              reached
                                  ? theme.colorScheme.error
                                  : theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  key: ValueKey('app_limit_chip_${item.packageName}'),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 8.0 : 10.0,
                    vertical: compact ? 4.0 : 5.5,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    limitBadgeText,
                    style: TextStyle(
                      fontSize: compact ? 10.0 : 11.0,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                    ),
                  ),
                ),
                if (!compact && onToggleGuard != null) ...[
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 44,
                    height: 28,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Switch.adaptive(
                        key: ValueKey('app_limit_toggle_${item.packageName}'),
                        value: item.hasLimit,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: onToggleGuard,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AppIconBadge extends StatelessWidget {
  const AppIconBadge({
    super.key,
    required this.appName,
    required this.packageName,
    required this.iconBytes,
    required this.size,
    required this.theme,
  });

  final String appName;
  final String packageName;
  final Uint8List? iconBytes;
  final double size;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    if (iconBytes != null && iconBytes!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.26),
        child: Image.memory(
          iconBytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }

    final initial = appName.trim().isNotEmpty
        ? appName.trim()[0].toUpperCase()
        : '?';
    final hash = packageName.codeUnits.fold<int>(0, (a, b) => a + b);
    const palette = [
      Color(0xFF4F46E5),
      Color(0xFF0EA5E9),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFFEC4899),
      Color(0xFF8B5CF6),
    ];
    final color = palette[hash % palette.length];

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: size * 0.48,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

Future<void> showSetAppDailyLimitSheet(
  BuildContext context,
  AppUsageLimitItem item,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => _SetAppDailyLimitSheet(initialItem: item),
  );
}

class _SetAppDailyLimitSheet extends ConsumerStatefulWidget {
  const _SetAppDailyLimitSheet({required this.initialItem});

  final AppUsageLimitItem initialItem;

  @override
  ConsumerState<_SetAppDailyLimitSheet> createState() =>
      _SetAppDailyLimitSheetState();
}

class _SetAppDailyLimitSheetState
    extends ConsumerState<_SetAppDailyLimitSheet> {
  static const List<int> _presets = [5, 10, 15, 20, 30, 45, 60, 90, 120, 180];
  late int _selectedMinutes;
  late final TextEditingController _minutesController;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _selectedMinutes = widget.initialItem.hasLimit
        ? widget.initialItem.limitMinutes
        : 60;
    _minutesController = TextEditingController(
      text: _selectedMinutes.toString(),
    );
  }

  @override
  void dispose() {
    _minutesController.dispose();
    super.dispose();
  }

  void _selectPreset(int minutes) {
    final clamped = minutes.clamp(1, 720);
    setState(() {
      _selectedMinutes = clamped;
      _minutesController.text = clamped.toString();
      _validationError = null;
    });
  }

  void _stepMinutes(int delta) {
    final current = int.tryParse(_minutesController.text.trim()) ?? _selectedMinutes;
    _selectPreset((current + delta).clamp(1, 720));
  }

  Future<void> _applyLimit() async {
    final parsed = int.tryParse(_minutesController.text.trim());
    if (parsed == null || parsed < 1 || parsed > 720) {
      setState(() {
        _validationError = 'Enter a daily limit between 1 and 720 minutes';
      });
      return;
    }
    await ref
        .read(appDailyLimitsProvider.notifier)
        .setLimit(widget.initialItem.packageName, parsed);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _removeLimit() async {
    await ref
        .read(appDailyLimitsProvider.notifier)
        .removeLimit(widget.initialItem.packageName);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(appDailyLimitsProvider);
    final notifier = ref.read(appDailyLimitsProvider.notifier);

    final liveItem = state.apps.firstWhere(
      (a) => a.packageName == widget.initialItem.packageName,
      orElse: () => widget.initialItem,
    );

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return AreteSurface.sheetSurface(
      context: context,
      radius: 28,
      blurSigma: 24,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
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
            Row(
              children: [
                AppIconBadge(
                  appName: liveItem.appName,
                  packageName: liveItem.packageName,
                  iconBytes: state.iconsByPackage[liveItem.packageName],
                  size: 40,
                  theme: theme,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        liveItem.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        liveItem.hasLimit
                            ? 'Used today: ${liveItem.formattedUsedTime} • Current limit: ${liveItem.formattedLimitTime}'
                            : 'Used today: ${liveItem.formattedUsedTime} • No daily limit',
                        style: TextStyle(
                          fontSize: 12,
                          color: liveItem.isLimitReached
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurface.withValues(
                                  alpha: 0.65,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              key: const ValueKey('toggle_app_limit_active_switch'),
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Enable Daily Limit & ReGain Guard',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                liveItem.hasLimit
                    ? 'Active: ${liveItem.formattedLimitTime} daily limit & mindful check-in'
                    : liveItem.savedLimitMinutes > 0
                    ? 'Guard OFF • Last saved limit: ${formatLimitMinutes(liveItem.savedLimitMinutes)}'
                    : 'Guard OFF • Turn on to protect this app automatically',
                style: const TextStyle(fontSize: 11.5),
              ),
              value: liveItem.hasLimit,
              onChanged: state.isUpdating
                  ? null
                  : (enabled) async {
                      await notifier.toggleLimitEnabled(
                        liveItem.packageName,
                        enabled,
                      );
                      if (!mounted) return;
                      final updated = ref
                          .read(appDailyLimitsProvider)
                          .apps
                          .firstWhere(
                            (a) => a.packageName == liveItem.packageName,
                            orElse: () => liveItem,
                          );
                      if (updated.hasLimit && updated.limitMinutes > 0) {
                        setState(() {
                          _selectedMinutes = updated.limitMinutes.clamp(1, 720);
                          _minutesController.text = _selectedMinutes.toString();
                          _validationError = null;
                        });
                      }
                    },
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Daily Time Limit',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  formatLimitMinutes(_selectedMinutes),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Quick -15m / -5m / +5m / +15m Steppers
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _stepMinutes(-15),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('-15m', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _stepMinutes(-5),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('-5m', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _stepMinutes(5),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('+5m', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _stepMinutes(15),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('+15m', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _presets.map((mins) {
                final isSelected = _selectedMinutes == mins;
                return ChoiceChip(
                  label: Text(formatLimitMinutes(mins)),
                  selected: isSelected,
                  onSelected: (_) => _selectPreset(mins),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('app_limit_minutes_input'),
              controller: _minutesController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Custom limit (minutes)',
                suffixText: 'min / day',
                errorText: _validationError,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (val) {
                final parsed = int.tryParse(val.trim());
                if (parsed != null && parsed != _selectedMinutes) {
                  setState(() {
                    _selectedMinutes = parsed;
                    _validationError = null;
                  });
                } else if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Ask "How long to use?" on open',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'ReGain mindful prompt • Emergency left today: ${liveItem.emergencyUsesRemaining}/${state.maxEmergencyUsesPerDay}',
                style: const TextStyle(fontSize: 11.5),
              ),
              value: liveItem.askBeforeOpen,
              onChanged: state.isUpdating
                  ? null
                  : (val) => notifier.setAppAskBeforeOpen(
                      liveItem.packageName,
                      val,
                    ),
            ),
            if (!state.isAccessibilityConnected) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.error.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 18,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Enable Areté Accessibility Service to block this app automatically once its daily limit is reached.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => notifier.openAccessibilitySettings(),
                      child: const Text('Enable'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                if (liveItem.hasLimit) ...[
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('remove_app_limit_button'),
                      onPressed: state.isUpdating ? null : _removeLimit,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                        side: BorderSide(color: theme.colorScheme.error),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Remove Limit'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('apply_app_limit_button'),
                    onPressed: state.isUpdating ? null : _applyLimit,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      liveItem.hasLimit ? 'Update Limit' : 'Apply Limit',
                      style: const TextStyle(fontWeight: FontWeight.w700),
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

Future<void> showAllAppsLimitsSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => const _AllAppsLimitsSheet(),
  );
}

enum _AllAppsFilter { all, limited, usedToday, blocked }

class _AllAppsLimitsSheet extends ConsumerStatefulWidget {
  const _AllAppsLimitsSheet();

  @override
  ConsumerState<_AllAppsLimitsSheet> createState() =>
      _AllAppsLimitsSheetState();
}

class _AllAppsLimitsSheetState extends ConsumerState<_AllAppsLimitsSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _AllAppsFilter _filter = _AllAppsFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(appDailyLimitsProvider);
    final notifier = ref.read(appDailyLimitsProvider.notifier);

    final q = _query.trim().toLowerCase();
    final filtered = state.apps.where((item) {
      if (q.isNotEmpty &&
          !item.appName.toLowerCase().contains(q) &&
          !item.packageName.toLowerCase().contains(q)) {
        return false;
      }
      switch (_filter) {
        case _AllAppsFilter.limited:
          return item.hasLimit;
        case _AllAppsFilter.usedToday:
          return item.usedSeconds > 0;
        case _AllAppsFilter.blocked:
          return item.isLimitReached;
        case _AllAppsFilter.all:
          return true;
      }
    }).toList();

    final maxHeight = MediaQuery.of(context).size.height * 0.82;

    return AreteSurface.sheetSurface(
      context: context,
      radius: 28,
      blurSigma: 24,
      child: SizedBox(
        height: maxHeight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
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
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'All Apps — Usage & Limits',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Total today: ${state.formattedTotalTime} • ${state.activeLimitsCount} app(s) limited',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.65,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!state.hasUsagePermission)
                TextButton(
                  onPressed: () => notifier.openUsageStatsSettings(),
                  child: const Text('Grant Stats'),
                ),
              IconButton(
                tooltip: 'Auto-Limit Unset Apps',
                icon: const Icon(Icons.auto_fix_high_rounded, size: 20),
                onPressed: state.isUpdating
                    ? null
                    : () => notifier.applySmartAutoLimits(overwrite: false),
              ),
              IconButton(
                tooltip: 'ReGain Guard Settings',
                icon: const Icon(Icons.tune_rounded, size: 20),
                onPressed: () => showReGainSettingsSheet(context),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('all_apps_search_field'),
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search any app on your phone...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('All (${state.apps.length})'),
                  selected: _filter == _AllAppsFilter.all,
                  onSelected: (_) =>
                      setState(() => _filter = _AllAppsFilter.all),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text('Limited (${state.activeLimitsCount})'),
                  selected: _filter == _AllAppsFilter.limited,
                  onSelected: (_) =>
                      setState(() => _filter = _AllAppsFilter.limited),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(
                    'Used Today (${state.apps.where((a) => a.usedSeconds > 0).length})',
                  ),
                  selected: _filter == _AllAppsFilter.usedToday,
                  onSelected: (_) =>
                      setState(() => _filter = _AllAppsFilter.usedToday),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text('Blocked (${state.blockedCount})'),
                  selected: _filter == _AllAppsFilter.blocked,
                  onSelected: (_) =>
                      setState(() => _filter = _AllAppsFilter.blocked),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No matching apps found',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _AppUsageLimitRowTile(
                        item: item,
                        iconBytes: state.iconsByPackage[item.packageName],
                        isDark: isDark,
                        compact: false,
                        onTap: () => showSetAppDailyLimitSheet(context, item),
                        onToggleGuard: state.isUpdating
                            ? null
                            : (enabled) => ref
                                .read(appDailyLimitsProvider.notifier)
                                .toggleLimitEnabled(item.packageName, enabled),
                      );
                    },
                  ),
          ),
        ],
          ),
        ),
      ),
    );
  }
}
