import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:arete/core/database/database_service.dart';
import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/core/theme/app_theme.dart';
import 'package:arete/features/habits/data/habit_repository.dart';
import 'package:arete/features/habits/domain/habit_model.dart';
import 'package:arete/features/today/presentation/today_screen.dart';

class _TestHabitsNotifier extends HabitsNotifier {
  _TestHabitsNotifier(super.repo, super.ref, List<Habit> initial) {
    state = AsyncValue.data(initial);
  }

  @override
  Future<void> loadHabits() async {
    // Keep seeded test state synchronously inside FakeAsync
  }

  @override
  Future<void> toggleHabitCompletion(String habitId, [String? dateIso]) async {
    final current = state.valueOrNull ?? const <Habit>[];
    state = AsyncValue.data([
      for (final h in current)
        if (h.id == habitId)
          h.copyWith(
            isCompletedToday: !h.isCompletedToday,
            currentStreak: !h.isCompletedToday ? h.currentStreak + 1 : 0,
          )
        else
          h,
    ]);
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Daily Habits Fixed-Size Scrollable Card Tests', () {
    late SharedPreferences prefs;
    late DatabaseService dbService;
    late List<Habit> seededHabits;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      dbService = DatabaseService.instance;
      await dbService.initDatabase(inMemory: true);

      final titles = [
        'Habit Alpha',
        'Habit Beta',
        'Habit Gamma',
        'Habit Delta',
        'Habit Epsilon',
        'Habit Zeta',
      ];
      final baseTime = DateTime(2026, 11, 16, 8, 0);
      seededHabits = [
        for (int i = 0; i < titles.length; i++)
          Habit(
            id: 'habit_$i',
            title: titles[i],
            createdAt: baseTime.add(Duration(minutes: i)),
          ),
      ];
    });

    tearDown(() async {
      await dbService.close();
    });

    testWidgets(
      'Card stays fixed at 244px height, scrolls all added habits internally, keeps header/footer fixed, and toggles completion',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              habitsProvider.overrideWith(
                (ref) => _TestHabitsNotifier(
                  HabitRepository(dbService),
                  ref,
                  seededHabits,
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              home: const TodayScreen(),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 10));

        // Switch carousel to the Habits card
        await tester.tap(find.text('Habits'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Daily Habits'), findsOneWidget);
        expect(find.text('0/6 Done'), findsOneWidget);
        expect(find.text('+ Add Habit'), findsOneWidget);
        expect(find.text('View All'), findsOneWidget);

        // Verify fixed outer card height, header bounds, and footer bounds before scroll
        final pageViewFinder = find.byType(PageView);
        expect(tester.getSize(pageViewFinder).height, 244.0);
        final headerRectBefore = tester.getRect(find.text('Daily Habits'));
        final footerRectBefore = tester.getRect(find.text('+ Add Habit'));

        // First habits visible; 6th habit initially scrolled below viewport
        expect(find.text('Habit Alpha'), findsOneWidget);
        expect(find.text('Habit Beta'), findsOneWidget);
        expect(find.text('Habit Zeta'), findsNothing);

        // Scroll ONLY the internal habits ListView inside the card
        final habitsListFinder = find.descendant(
          of: pageViewFinder,
          matching: find.byType(ListView),
        );
        expect(habitsListFinder, findsOneWidget);

        await tester.drag(habitsListFinder, const Offset(0, -260));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Habit Zeta'), findsOneWidget);
        expect(find.text('Habit Alpha'), findsNothing);

        // Outer card height, header, and footer remained fixed after scroll
        expect(tester.getSize(pageViewFinder).height, 244.0);
        expect(tester.getRect(find.text('Daily Habits')), headerRectBefore);
        expect(tester.getRect(find.text('+ Add Habit')), footerRectBefore);

        // Complete Habit Zeta directly inside the scrolled card
        final zetaRow = find.ancestor(
          of: find.text('Habit Zeta'),
          matching: find.byType(Row),
        ).first;
        final zetaCircle = find.descendant(
          of: zetaRow,
          matching: find.byType(GestureDetector),
        ).first;
        await tester.tap(zetaCircle);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('1/6 Done'), findsOneWidget);
        expect(tester.getSize(pageViewFinder).height, 244.0);
        expect(tester.getRect(find.text('Daily Habits')), headerRectBefore);
        expect(tester.getRect(find.text('+ Add Habit')), footerRectBefore);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 10));
      },
    );
  });
}
