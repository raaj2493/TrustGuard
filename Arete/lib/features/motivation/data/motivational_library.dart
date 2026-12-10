/// Entry in the single shared motivational message library.
/// Both partners/users receive a rotating mix across all categories with no
/// per-user profiles or device specialization.
class MotivationalMessageItem {
  final String id;
  final String categoryId;
  final String categoryLabel;
  final String title;
  final String shortText;
  final String extendedNote;
  final String? inspirationTag;

  const MotivationalMessageItem({
    required this.id,
    required this.categoryId,
    required this.categoryLabel,
    required this.title,
    required this.shortText,
    required this.extendedNote,
    this.inspirationTag,
  });

  factory MotivationalMessageItem.fromMap(Map<dynamic, dynamic> map) {
    return MotivationalMessageItem(
      id: map['id']?.toString() ?? '',
      categoryId: map['categoryId']?.toString() ?? 'discipline',
      categoryLabel: map['categoryLabel']?.toString() ?? 'Discipline & Focus',
      title: map['title']?.toString() ?? 'Your Daily Motivation',
      shortText: map['shortText']?.toString() ?? '',
      extendedNote: map['extendedNote']?.toString() ?? '',
      inspirationTag: map['inspirationTag']?.toString(),
    );
  }
}

class MotivationalStatus {
  final bool enabled;
  final int nextTriggerMs;
  final int lastDeliveredAtMs;
  final String? lastMessageId;
  final List<String> recentIds;
  final bool suppressedByUltraFocus;

  const MotivationalStatus({
    required this.enabled,
    required this.nextTriggerMs,
    required this.lastDeliveredAtMs,
    this.lastMessageId,
    this.recentIds = const [],
    this.suppressedByUltraFocus = false,
  });

  factory MotivationalStatus.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return const MotivationalStatus(enabled: true, nextTriggerMs: 0, lastDeliveredAtMs: 0);
    }
    final rawRecent = (map['recentIds'] as List?) ?? const [];
    return MotivationalStatus(
      enabled: map['enabled'] as bool? ?? true,
      nextTriggerMs: (map['nextTriggerMs'] as num?)?.toInt() ?? 0,
      lastDeliveredAtMs: (map['lastDeliveredAtMs'] as num?)?.toInt() ?? 0,
      lastMessageId: map['lastMessageId']?.toString(),
      recentIds: rawRecent.map((e) => e.toString()).toList(),
      suppressedByUltraFocus: map['suppressedByUltraFocus'] as bool? ?? false,
    );
  }
}

const List<MotivationalMessageItem> fallbackSharedMotivationalMessages = [
  MotivationalMessageItem(
    id: 'ft_1',
    categoryId: 'future_together',
    categoryLabel: 'Shared Future & Growth',
    title: 'A Reminder for Your Dreams',
    shortText:
        'One day, you want to marry each other. Build a future you both can be proud of.',
    extendedNote:
        'Every focused session today builds stability, confidence, and freedom for the life you and Ashu want to share tomorrow.',
  ),
  MotivationalMessageItem(
    id: 'ac_1',
    categoryId: 'academic_cgpa',
    categoryLabel: 'Academic & CGPA',
    title: 'Your Daily Motivation',
    shortText:
        'This semester deserves your best CGPA. Start working for it today.',
    extendedNote:
        'Top semester results are decided in ordinary weekday study blocks long before final exams arrive.',
  ),
  MotivationalMessageItem(
    id: 'cc_1',
    categoryId: 'coding_career',
    categoryLabel: 'Coding & Career',
    title: 'Builder Mindset',
    shortText: "Think like Tony Stark. Don't just use technology. Build it.",
    extendedNote:
        'Move from passive consumer to AI-native engineer: sketch the system, write the code, debug until it works.',
    inspirationTag: 'Tony Stark Inspired',
  ),
  MotivationalMessageItem(
    id: 'ds_1',
    categoryId: 'discipline',
    categoryLabel: 'Discipline & Focus',
    title: 'Your Daily Motivation',
    shortText: 'You can do it. Start with just the next 30 minutes.',
    extendedNote:
        'Do not negotiate with overwhelm. Set 30 minutes on the Focus Timer and earn one clean win.',
  ),
  MotivationalMessageItem(
    id: 'ch_steve_1',
    categoryId: 'character_inspired',
    categoryLabel: 'Mindset Mentors',
    title: 'Your Daily Motivation',
    shortText: 'Stay disciplined even when nobody is watching.',
    extendedNote:
        "Original inspiration from Steve Rogers' steadiness: integrity and steady grit show up long before applause arrives.",
    inspirationTag: 'Steve Rogers • Discipline',
  ),
  MotivationalMessageItem(
    id: 'ch_shelby_1',
    categoryId: 'character_inspired',
    categoryLabel: 'Mindset Mentors',
    title: 'Strategic Mindset',
    shortText: 'Think ahead. Stay calm. Execute your plan.',
    extendedNote:
        "Original inspiration from Thomas Shelby's composure: slow your breathing, map the next three steps, and execute cleanly.",
    inspirationTag: 'Thomas Shelby • Strategy',
  ),
];
