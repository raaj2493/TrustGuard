import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/app_settings_provider.dart';
import '../theme/arete_calm_backdrop.dart';
import '../theme/movie_edition_theme.dart';
import '../theme/scenic_theme_extension.dart';
import '../../features/focus/presentation/app_blocker_settings_screen.dart';
import '../../features/focus/presentation/focus_screen.dart';
import '../../features/habits/presentation/habits_screen.dart';
import '../../features/learn/presentation/category_detail_screen.dart';
import '../../features/learn/presentation/learn_screen.dart';
import '../../features/learn/presentation/project_detail_screen.dart';
import '../../features/learn/presentation/roadmap_detail_screen.dart';
import '../../features/motivation/presentation/motivation_screen.dart';
import '../../features/navigation/presentation/main_scaffold.dart';
import '../../features/navigation/presentation/more_screen.dart';
import '../../features/notes/domain/note_model.dart';
import '../../features/notes/presentation/note_editor_screen.dart';
import '../../features/notes/presentation/notes_screen.dart';
import '../../features/progress/presentation/progress_screen.dart';
import '../../features/screentime/presentation/digital_wellbeing_screen.dart';
import '../../features/screentime/presentation/reels_analytics_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/stress_relief/presentation/stress_relief_screen.dart';
import '../../features/tasks/presentation/tasks_screen.dart';
import '../../features/today/presentation/today_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

class _MovieEditionRouteShell extends ConsumerWidget {
  final Widget child;
  final int tabIndex;

  const _MovieEditionRouteShell({
    required this.child,
    this.tabIndex = 0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final isMovieEdition = settings.isMovieEdition;
    final isScenicTheme = settings.isScenicTheme;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    if (isMovieEdition) {
      return MovieEditionBackdropScope(
        hasBackdrop: true,
        child: ScenicThemeBackdropScope(
          hasBackdrop: false,
          child: Stack(
            children: [
              Positioned.fill(
                child: MovieEditionBackdropLayer(
                  colorPalette: settings.colorPalette,
                  chapter: settings.movieChapter,
                  tabIndex: tabIndex,
                  isDark: isDark,
                ),
              ),
              child,
            ],
          ),
        ),
      );
    }
    if (isScenicTheme) {
      return MovieEditionBackdropScope(
        hasBackdrop: false,
        child: ScenicThemeBackdropScope(
          hasBackdrop: true,
          child: Stack(
            children: [
              Positioned.fill(
                child: ScenicThemeBackdropLayer(
                  scenicId: settings.colorPalette,
                  tabIndex: tabIndex,
                  isDark: isDark,
                ),
              ),
              child,
            ],
          ),
        ),
      );
    }
    return MovieEditionBackdropScope(
      hasBackdrop: true,
      child: ScenicThemeBackdropScope(
        hasBackdrop: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: theme.scaffoldBackgroundColor,
                child: AreteCalmBackdrop(isDark: isDark, seedOffset: tabIndex),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const SplashScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return MainScaffold(navigationShell: navigationShell);
      },
      branches: [
        // Tab 1: Today
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/today',
              builder: (context, state) => const TodayScreen(),
            ),
          ],
        ),

        // Tab 2: Tasks & Goals
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/tasks',
              builder: (context, state) => const TasksScreen(),
            ),
          ],
        ),

        // Tab 3: Focus Timer
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/focus',
              builder: (context, state) => const FocusScreen(),
              routes: [
                GoRoute(
                  path: 'apps',
                  builder: (context, state) => const AppBlockerSettingsScreen(),
                ),
              ],
            ),
          ],
        ),

        // Tab 4: Learn
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/learn',
              builder: (context, state) => const LearnScreen(),
              routes: [
                GoRoute(
                  path: 'category/:id',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) {
                    final id = state.pathParameters['id']!;
                    return _MovieEditionRouteShell(
                      tabIndex: 3,
                      child: CategoryDetailScreen(categoryId: id),
                    );
                  },
                ),
                GoRoute(
                  path: 'roadmap/:id',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) {
                    final id = state.pathParameters['id']!;
                    return _MovieEditionRouteShell(
                      tabIndex: 3,
                      child: RoadmapDetailScreen(roadmapId: id),
                    );
                  },
                ),
                GoRoute(
                  path: 'project/:id',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) {
                    final id = state.pathParameters['id']!;
                    return _MovieEditionRouteShell(
                      tabIndex: 3,
                      child: ProjectDetailScreen(projectId: id),
                    );
                  },
                ),
              ],
            ),
          ],
        ),

        // Tab 5: More (Habits, Notes, Progress, Settings)
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/more',
              builder: (context, state) => const MoreScreen(),
              routes: [
                GoRoute(
                  path: 'habits',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => const _MovieEditionRouteShell(
                    tabIndex: 4,
                    child: HabitsScreen(),
                  ),
                ),
                GoRoute(
                  path: 'notes',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => const _MovieEditionRouteShell(
                    tabIndex: 4,
                    child: NotesScreen(),
                  ),
                  routes: [
                    GoRoute(
                      path: 'edit',
                      parentNavigatorKey: _rootNavigatorKey,
                      builder: (context, state) {
                        final note = state.extra as Note?;
                        return _MovieEditionRouteShell(
                          tabIndex: 4,
                          child: NoteEditorScreen(note: note),
                        );
                      },
                    ),
                  ],
                ),
                GoRoute(
                  path: 'progress',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => const _MovieEditionRouteShell(
                    tabIndex: 4,
                    child: ProgressScreen(),
                  ),
                ),
                GoRoute(
                  path: 'wellbeing',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => const _MovieEditionRouteShell(
                    tabIndex: 4,
                    child: DigitalWellbeingScreen(),
                  ),
                ),
                GoRoute(
                  path: 'reels',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => const _MovieEditionRouteShell(
                    tabIndex: 0,
                    child: ReelsAnalyticsScreen(),
                  ),
                ),
                GoRoute(
                  path: 'motivation',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => const _MovieEditionRouteShell(
                    tabIndex: 4,
                    child: MotivationScreen(),
                  ),
                ),
                GoRoute(
                  path: 'stress-relief',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => const _MovieEditionRouteShell(
                    tabIndex: 4,
                    child: StressReliefScreen(),
                  ),
                ),
                GoRoute(
                  path: 'settings',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => const _MovieEditionRouteShell(
                    tabIndex: 4,
                    child: SettingsScreen(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);
