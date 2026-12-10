import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/arete_bottom_sheet.dart';
import '../../../core/widgets/arete_button.dart';
import '../../../core/widgets/arete_text_field.dart';
import '../../learn/data/learning_hub_repository.dart';
import '../data/goal_repository.dart';
import '../domain/goal_model.dart';

class GoalFormSheet extends ConsumerStatefulWidget {
  final Goal? goal;

  const GoalFormSheet({super.key, this.goal});

  static Future<void> show(BuildContext context, {Goal? goal}) {
    return AreteBottomSheet.show(
      context: context,
      title: goal == null ? 'New Sprint Goal' : 'Edit Goal',
      child: GoalFormSheet(goal: goal),
    );
  }

  @override
  ConsumerState<GoalFormSheet> createState() => _GoalFormSheetState();
}

class _GoalFormSheetState extends ConsumerState<GoalFormSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _focusHoursController;
  final List<TextEditingController> _starterTaskControllers = [];

  late Color _selectedColor;
  late String _horizonType; // 'week', 'month', 'quarter', 'year', 'custom'
  late DateTime _targetDate;

  @override
  void initState() {
    super.initState();
    final g = widget.goal;
    _titleController = TextEditingController(text: g?.title ?? '');
    _descController = TextEditingController(text: g?.description ?? '');
    _focusHoursController = TextEditingController(
      text: g?.targetFocusMinutes != null && g!.targetFocusMinutes! > 0
          ? (g.targetFocusMinutes! / 60).round().toString()
          : '',
    );

    if (g?.color != null) {
      _selectedColor =
          Color(int.parse(g!.color!.replaceFirst('#', '0xFF')));
    } else {
      _selectedColor = AppColors.categoryPalette.first;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (g != null) {
      _horizonType = g.horizonType;
      _targetDate = g.targetDate ?? today.add(const Duration(days: 30));
    } else {
      _horizonType = 'month';
      _targetDate = today.add(const Duration(days: 30));
      // Start with 2 quick starter task inputs so new goals never start empty
      _starterTaskControllers.add(TextEditingController());
      _starterTaskControllers.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _focusHoursController.dispose();
    for (final c in _starterTaskControllers) {
      c.dispose();
    }
    super.dispose();
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  int get _daysFromToday => _targetDate.difference(_today).inDays;

  void _selectHorizon(String type, int days) {
    setState(() {
      _horizonType = type;
      _targetDate = _today.add(Duration(days: days));
    });
  }

  Future<void> _pickCustomDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate.isBefore(_today) ? _today.add(const Duration(days: 14)) : _targetDate,
      firstDate: _today,
      lastDate: _today.add(const Duration(days: 365 * 5)),
    );
    if (picked != null && mounted) {
      setState(() {
        _horizonType = 'custom';
        _targetDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  void _addStarterTaskField() {
    if (_starterTaskControllers.length >= 5) return;
    setState(() {
      _starterTaskControllers.add(TextEditingController());
    });
  }

  void _removeStarterTaskField(int index) {
    if (_starterTaskControllers.length <= 1) {
      _starterTaskControllers[0].clear();
      return;
    }
    setState(() {
      final ctrl = _starterTaskControllers.removeAt(index);
      ctrl.dispose();
    });
  }

  Future<void> _importFromRoadmap() async {
    final roadmaps = await ref.read(learningRoadmapsProvider.future);
    if (!mounted) return;
    if (roadmaps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No roadmaps found in Learn yet.')),
      );
      return;
    }

    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  'Import from Learn Roadmap',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: roadmaps.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final r = roadmaps[idx];
                    return ListTile(
                      leading: Icon(
                        Icons.route_rounded,
                        color: theme.colorScheme.primary,
                      ),
                      title: Text(
                        r.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('${r.totalTopics} topics'),
                      onTap: () => Navigator.of(ctx).pop(r.id),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );

    if (selected == null || !mounted) return;
    final repo = ref.read(learningHubRepositoryProvider);
    final detail = await repo.getRoadmapById(selected);
    if (detail == null || !mounted) return;

    setState(() {
      _titleController.text = detail.title;
      if (detail.description != null && detail.description!.isNotEmpty) {
        _descController.text = detail.description!;
      }
      final phaseTitles = detail.phases
          .map((p) => p.title.trim())
          .where((t) => t.isNotEmpty)
          .take(5)
          .toList();
      if (phaseTitles.isNotEmpty) {
        for (final c in _starterTaskControllers) {
          c.dispose();
        }
        _starterTaskControllers.clear();
        for (final t in phaseTitles) {
          _starterTaskControllers.add(TextEditingController(text: t));
        }
      }
    });
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    final hexColor =
        '#${_selectedColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
    final now = DateTime.now();
    final hours = int.tryParse(_focusHoursController.text.trim());
    final targetFocusMin = (hours != null && hours > 0) ? hours * 60 : null;

    final starterTasks = _starterTaskControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    final goal = widget.goal != null
        ? widget.goal!.copyWith(
            title: title,
            description: _descController.text.trim().isEmpty
                ? null
                : _descController.text.trim(),
            color: hexColor,
            targetDate: _targetDate,
            horizonType: _horizonType,
            targetFocusMinutes: targetFocusMin,
            clearTargetFocusMinutes: targetFocusMin == null,
            updatedAt: now,
          )
        : Goal(
            id: const Uuid().v4(),
            title: title,
            description: _descController.text.trim().isEmpty
                ? null
                : _descController.text.trim(),
            color: hexColor,
            targetDate: _targetDate,
            horizonType: _horizonType,
            targetFocusMinutes: targetFocusMin,
            createdAt: now,
            updatedAt: now,
          );

    if (widget.goal != null) {
      ref.read(goalsProvider.notifier).updateGoal(goal, newSubtasks: starterTasks);
    } else {
      ref.read(goalsProvider.notifier).addGoal(goal, initialSubtasks: starterTasks);
    }

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final dateFormatted = DateFormat('MMM d, yyyy').format(_targetDate);
    final days = _daysFromToday;
    final daysSummary = days == 0
        ? 'Due today'
        : days > 0
            ? '$days ${days == 1 ? 'day' : 'days'} from today • $dateFormatted'
            : '${days.abs()}d overdue • $dateFormatted';

    final horizons = <(String, String, int)>[
      ('week', '1 Week', 7),
      ('month', '1 Month', 30),
      ('quarter', '90 Days', 90),
      ('year', '1 Year', 365),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.goal == null) ...[
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
              onPressed: _importFromRoadmap,
              icon: const Icon(Icons.route_rounded, size: 15),
              label: const Text(
                'Import from Roadmap',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],

        AreteTextField(
          label: 'Goal Title',
          hint: 'e.g., Ship Areté v2, Master COA Units 1–4',
          controller: _titleController,
          autofocus: widget.goal == null,
        ),
        const SizedBox(height: 12),

        AreteTextField(
          label: 'Note (optional)',
          hint: 'What does "done" look like?',
          controller: _descController,
          maxLines: 2,
        ),
        const SizedBox(height: 16),

        // Time Horizon Selector
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'TIME HORIZON',
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 1.1,
                fontWeight: FontWeight.w800,
                color: cs.onSurfaceVariant,
              ),
            ),
            Text(
              daysSummary,
              style: theme.textTheme.labelSmall?.copyWith(
                color: cs.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ...horizons.map((h) {
              final selected = _horizonType == h.$1;
              return ChoiceChip(
                label: Text(h.$2),
                selected: selected,
                showCheckmark: false,
                selectedColor: cs.primaryContainer,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? cs.primary : cs.onSurface,
                ),
                side: BorderSide(
                  color: selected
                      ? cs.primary
                      : cs.outlineVariant.withValues(alpha: 0.5),
                ),
                onSelected: (_) => _selectHorizon(h.$1, h.$3),
              );
            }),
            ChoiceChip(
              avatar: Icon(
                Icons.calendar_today_rounded,
                size: 14,
                color: _horizonType == 'custom'
                    ? cs.primary
                    : cs.onSurfaceVariant,
              ),
              label: const Text('Custom Date'),
              selected: _horizonType == 'custom',
              showCheckmark: false,
              selectedColor: cs.primaryContainer,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: _horizonType == 'custom'
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: _horizonType == 'custom' ? cs.primary : cs.onSurface,
              ),
              side: BorderSide(
                color: _horizonType == 'custom'
                    ? cs.primary
                    : cs.outlineVariant.withValues(alpha: 0.5),
              ),
              onSelected: (_) => _pickCustomDate(),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Quick Initial Tasks Builder (1-5 starter tasks)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              widget.goal == null ? 'STARTER TASKS (1–5)' : 'ADD NEW TASKS',
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 1.1,
                fontWeight: FontWeight.w800,
                color: cs.onSurfaceVariant,
              ),
            ),
            if (_starterTaskControllers.length < 5)
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                ),
                onPressed: _addStarterTaskField,
                icon: const Icon(Icons.add_rounded, size: 15),
                label: const Text(
                  'Add task',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ...List.generate(_starterTaskControllers.length, (i) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _starterTaskControllers[i],
                    textCapitalization: TextCapitalization.sentences,
                    style: theme.textTheme.bodyMedium,
                    decoration: InputDecoration(
                      hintText: 'Milestone ${i + 1}...',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      filled: true,
                      fillColor: cs.onSurface.withValues(alpha: 0.03),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: cs.outlineVariant.withValues(alpha: 0.45),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: cs.outlineVariant.withValues(alpha: 0.45),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cs.primary, width: 1.3),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: cs.onSurfaceVariant,
                  ),
                  onPressed: () => _removeStarterTaskField(i),
                ),
              ],
            ),
          );
        }),

        const SizedBox(height: 10),

        // Optional Focus Target + Color Accent Row
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: 116,
              child: AreteTextField(
                label: 'Focus Target (hrs)',
                hint: 'e.g. 20',
                controller: _focusHoursController,
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Color', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: AppColors.categoryPalette.map((color) {
                        final isSelected =
                            color.toARGB32() == _selectedColor.toARGB32();
                        return GestureDetector(
                          onTap: () => setState(() => _selectedColor = color),
                          child: Container(
                            margin: const EdgeInsets.only(right: 10),
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: isSelected
                                  ? Border.all(color: cs.onSurface, width: 2.2)
                                  : null,
                            ),
                            child: isSelected
                                ? const Icon(
                                    Icons.check,
                                    size: 15,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        AreteButton(
          label: widget.goal == null ? 'Create Sprint Goal' : 'Save Changes',
          onPressed: _save,
          fullWidth: true,
        ),
      ],
    );
  }
}
