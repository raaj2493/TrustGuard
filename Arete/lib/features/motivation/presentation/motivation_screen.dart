import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/widgets/arete_card.dart';
import '../../focus/presentation/focus_timer_controller.dart';
import '../../notifications/data/notification_providers.dart';
import '../data/motivational_library.dart';

class MotivationScreen extends ConsumerStatefulWidget {
  const MotivationScreen({super.key});

  @override
  ConsumerState<MotivationScreen> createState() => _MotivationScreenState();
}

class _MotivationScreenState extends ConsumerState<MotivationScreen> {
  String _selectedCategory = 'all';
  bool _loading = true;
  MotivationalStatus _status = const MotivationalStatus(
    enabled: true,
    nextTriggerMs: 0,
    lastDeliveredAtMs: 0,
  );
  List<MotivationalMessageItem> _messages = fallbackSharedMotivationalMessages;

  static const _categoryFilters = <(String id, String label)>[
    ('all', 'All Mixed'),
    ('future_together', 'Future & Growth'),
    ('academic_cgpa', 'CGPA & Exams'),
    ('coding_career', 'Coding & Career'),
    ('discipline', 'Discipline'),
    ('character_inspired', 'Mentors'),
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final service = ref.read(notificationServiceProvider);
    final status = await service.getMotivationStatus();
    final msgs = await service.getMotivationalMessages();
    if (!mounted) return;
    setState(() {
      _status = status;
      if (msgs.isNotEmpty) {
        _messages = msgs;
      }
      _loading = false;
    });
  }

  Future<void> _toggleEnabled(bool enabled) async {
    final updated = await ref
        .read(notificationServiceProvider)
        .setMotivationEnabled(enabled);
    if (!mounted) return;
    setState(() {
      _status = updated;
    });
  }

  Future<void> _sendPreviewNotification() async {
    final res = await ref
        .read(notificationServiceProvider)
        .sendTestMotivationalNotification();
    if (!mounted) return;
    final sent = res['sent'] == true;
    final updatedStatus = res['status'] as MotivationalStatus?;
    if (updatedStatus != null) {
      setState(() => _status = updatedStatus);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Motivational heads-up notification delivered.'
              : 'Motivational notifications are paused during active Ultra Focus.',
        ),
      ),
    );
  }

  String _formatNextTrigger(int triggerMs) {
    if (_status.suppressedByUltraFocus) {
      return 'Paused during active Ultra Focus';
    }
    if (!_status.enabled) {
      return 'Reminders are currently OFF';
    }
    if (triggerMs <= 0) {
      return 'Scheduled every 30–45 minutes (randomized mixed themes)';
    }
    final dt = DateTime.fromMillisecondsSinceEpoch(triggerMs);
    final timeStr = DateFormat('h:mm a').format(dt);
    return 'Next mixed reminder around $timeStr (30–45m random window)';
  }

  @override
  Widget build(BuildContext context) {
    final timerState = ref.watch(focusTimerProvider);
    if (timerState.state == TimerState.running &&
        timerState.isUltraFocusSession) {
      // Strict Part 5.10 isolation: never display motivational UI during active Ultra Focus
      return const Scaffold(
        backgroundColor: Color(0xFF0A0C10),
        body: SizedBox.shrink(),
      );
    }

    final theme = Theme.of(context);
    final filtered = _selectedCategory == 'all'
        ? _messages
        : _messages.where((m) => m.categoryId == _selectedCategory).toList();
    final featured = _messages.firstWhere(
      (m) => m.id == _status.lastMessageId,
      orElse: () => _messages.first,
    );

    return Scaffold(
      backgroundColor: AreteScreenCanvas.hasParentBackdropOf(context)
          ? Colors.transparent
          : null,
      appBar: AppBar(
        title: const Text('Daily Motivation'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
              children: [
                // 1. Spotlight Reflection Card
                AreteCard(
                  backgroundColor:
                      theme.colorScheme.primary.withValues(alpha: 0.10),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            featured.categoryLabel.toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        featured.shortText,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        featured.extendedNote,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                      if (featured.inspirationTag != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          featured.inspirationTag!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 2. Notification Cadence Control Card
                AreteCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Smart Mentor Notifications',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _formatNextTrigger(_status.nextTriggerMs),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            key: const Key('motivation_enabled_switch'),
                            value: _status.enabled,
                            onChanged: _toggleEnabled,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            key: const Key('motivation_send_preview_button'),
                            onPressed: _sendPreviewNotification,
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                              size: 18,
                            ),
                            label: const Text('Send Motivation Now'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 3. Category Filter Strip
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categoryFilters.map((cat) {
                      final selected = _selectedCategory == cat.$1;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat.$2),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = cat.$1),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 12),

                // 4. Shared Library Feed
                for (final item in filtered) ...[
                  AreteCard(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                item.categoryLabel,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (item.inspirationTag != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  item.inspirationTag!,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.shortText,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          item.extendedNote,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }
}
