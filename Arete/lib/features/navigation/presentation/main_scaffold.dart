import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/arete_appearance_theme.dart';
import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/theme/movie_edition_theme.dart';
import '../../../core/theme/scenic_theme_extension.dart';
import '../../focus/data/pip_service.dart';
import '../../focus/presentation/focus_timer_controller.dart';
import '../../focus/presentation/zen_focus_overlay.dart';
import '../../focus/presentation/widgets/pip_focus_view.dart';

class MainScaffold extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainScaffold({super.key, required this.navigationShell});

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPipMode = ref.watch(pipModeProvider);
    if (isPipMode) {
      return const PipFocusView();
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final settings = ref.watch(appSettingsProvider);
    final isMovieEdition = settings.isMovieEdition;
    final isScenicTheme = settings.isScenicTheme;
    final timerState = ref.watch(focusTimerProvider);
    final isZenMode = timerState.isZenMode;
    final ultraFocusActive =
        timerState.state == TimerState.running &&
        timerState.isUltraFocusSession;
    if (ultraFocusActive && navigationShell.currentIndex != 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && navigationShell.currentIndex != 2) {
          navigationShell.goBranch(2);
        }
      });
    }
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final hidePill = isZenMode || keyboardOpen || ultraFocusActive;

    return MovieEditionBackdropScope(
      hasBackdrop: !ultraFocusActive && !isScenicTheme,
      child: ScenicThemeBackdropScope(
        hasBackdrop: !ultraFocusActive && isScenicTheme,
        child: PopScope(
          canPop: !ultraFocusActive,
          child: Scaffold(
            backgroundColor: ultraFocusActive ? const Color(0xFF000000) : null,
            extendBody: true,
            body: Stack(
              children: [
                if (isMovieEdition && !ultraFocusActive)
                  Positioned.fill(
                    child: MovieEditionBackdropLayer(
                      colorPalette: settings.colorPalette,
                      chapter: settings.movieChapter,
                      tabIndex: navigationShell.currentIndex,
                      isDark: isDark,
                    ),
                  )
                else if (isScenicTheme && !ultraFocusActive)
                  Positioned.fill(
                    child: ScenicThemeBackdropLayer(
                      scenicId: settings.colorPalette,
                      tabIndex: navigationShell.currentIndex,
                      isDark: isDark,
                    ),
                  )
                else if (!ultraFocusActive)
                  Positioned.fill(
                    child: ColoredBox(
                      color: theme.scaffoldBackgroundColor,
                      child: AreteCalmBackdrop(
                        isDark: isDark,
                        seedOffset: navigationShell.currentIndex,
                      ),
                    ),
                  ),

            // 1. Content view with smooth fade transitions (hidden when Zen Mode is active to prevent any overlap)
            Positioned.fill(
              child: Visibility(
                visible: !isZenMode,
                maintainState: true,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(opacity: animation, child: child);
                  },
                  child: KeyedSubtree(
                    key: ValueKey<int>(navigationShell.currentIndex),
                    child: navigationShell,
                  ),
                ),
              ),
            ),

            // 1.5 Soft bottom gradient fade mask behind floating dock so scrolling cards fade smoothly
            if (!hidePill)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 110 + MediaQuery.of(context).padding.bottom,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          theme.scaffoldBackgroundColor.withValues(alpha: 0.0),
                          theme.scaffoldBackgroundColor.withValues(
                            alpha: isDark ? 0.58 : 0.52,
                          ),
                          theme.scaffoldBackgroundColor.withValues(
                            alpha: isDark ? 0.88 : 0.84,
                          ),
                        ],
                        stops: const [0.0, 0.52, 1.0],
                      ),
                    ),
                  ),
                ),
              ),

            // 2. Serene Translucent Floating Pill Nav Bar
            AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              left: 20,
              right: 20,
              bottom: hidePill
                  ? -120
                  : (14 + MediaQuery.of(context).padding.bottom),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeInOut,
                opacity: hidePill ? 0.0 : 1.0,
                child: IgnorePointer(
                  ignoring: hidePill,
                  child: _FloatingPillNavBar(
                    currentIndex: navigationShell.currentIndex,
                    onTap: _onTap,
                    isDark: isDark,
                    isMovieEdition: isMovieEdition,
                    isScenicTheme: isScenicTheme,
                  ),
                ),
              ),
            ),

            // 3. Immersive Full-Screen Zen Overlay Mode (fixed inset-0 z-50)
            if (isZenMode) const Positioned.fill(child: ZenFocusOverlay()),
          ],
        ),
      ),
      ),
      ),
    );
  }
}

class _FloatingPillNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool isDark;
  final bool isMovieEdition;
  final bool isScenicTheme;

  const _FloatingPillNavBar({
    required this.currentIndex,
    required this.onTap,
    required this.isDark,
    required this.isMovieEdition,
    required this.isScenicTheme,
  });

  static const _items = [
    _NavItem(
      label: 'Today',
      activeIcon: Icons.wb_sunny,
      inactiveIcon: Icons.wb_sunny_outlined,
    ),
    _NavItem(
      label: 'Tasks',
      activeIcon: Icons.check_circle,
      inactiveIcon: Icons.check_circle_outline,
    ),
    _NavItem(
      label: 'Focus',
      activeIcon: Icons.timer,
      inactiveIcon: Icons.timer_outlined,
    ),
    _NavItem(
      label: 'Learn',
      activeIcon: Icons.menu_book,
      inactiveIcon: Icons.menu_book_outlined,
    ),
    _NavItem(
      label: 'More',
      activeIcon: Icons.more_horiz,
      inactiveIcon: Icons.more_horiz,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appearance = AreteAppearanceTheme.of(context);
    final useGlass = isMovieEdition || appearance.glassmorphismEffects;
    final useGradient = isMovieEdition || appearance.gradientEffects;

    // High contrast specs matching active theme palette (works cleanly for Obsidian OLED, Movie Edition, Pastel & Minimal palettes)
    final activeIndicatorColor = theme.colorScheme.primaryContainer;
    final activeTextColor = theme.colorScheme.onPrimaryContainer;
    final inactiveTextColor = (isMovieEdition || isScenicTheme)
        ? theme.colorScheme.onSurface.withValues(alpha: 0.74)
        : theme.colorScheme.onSurfaceVariant;

    final glassTop = isDark
        ? Color.lerp(
            theme.colorScheme.surfaceContainer,
            Colors.white,
            0.08,
          )!.withValues(alpha: isMovieEdition ? 0.54 : 0.58)
        : Colors.white.withValues(alpha: isMovieEdition ? 0.64 : 0.68);
    final glassBottom = isDark
        ? theme.colorScheme.surface.withValues(alpha: isMovieEdition ? 0.40 : 0.46)
        : Color.lerp(
            theme.colorScheme.surface,
            theme.colorScheme.primaryContainer,
            0.22,
          )!.withValues(alpha: 0.48);
    final glassBorder = isDark
        ? Colors.white.withValues(alpha: 0.24)
        : Colors.white.withValues(alpha: 0.92);

    final BoxDecoration navDecoration = !useGlass
        ? BoxDecoration(
            color: appearance.solidNavBarSurface.withValues(alpha: 1.0),
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(
              color: isDark ? const Color(0xFF2A2E31) : const Color(0xFFE5E5DF),
              width: 1.0,
            ),
          )
        : !useGradient
            ? BoxDecoration(
                color: appearance.solidNavBarSurface
                    .withValues(alpha: isDark ? 0.68 : 0.78),
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: glassBorder, width: 1.15),
              )
            : BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [glassTop, glassBottom],
                ),
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: glassBorder, width: 1.15),
              );

    final Widget navContent = Container(
      decoration: navDecoration,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = (constraints.maxWidth - 10) / _items.length;

          return Stack(
            children: [
              // Subtle top specular rim across the liquid-glass bar (Glass ON + Gradient ON)
              if (useGlass && useGradient)
                Positioned(
                  top: 0,
                  left: 24,
                  right: 24,
                  height: 1.1,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.white.withValues(
                              alpha: isDark ? 0.30 : 0.90,
                            ),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              // Calm Silk Active Pill Physics
              AnimatedPositioned(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                left: 5 + (currentIndex * tabWidth),
                top: 5,
                width: tabWidth,
                height: 50,
                child: Container(
                  decoration: BoxDecoration(
                    color: useGradient ? null : activeIndicatorColor,
                    gradient: useGradient
                        ? LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              activeIndicatorColor.withValues(
                                alpha: isDark ? 0.88 : 0.96,
                              ),
                              activeIndicatorColor.withValues(
                                alpha: isDark ? 0.62 : 0.76,
                              ),
                            ],
                          )
                        : null,
                    borderRadius: BorderRadius.circular(9999),
                    border: useGlass
                        ? Border.all(
                            color: Colors.white
                                .withValues(alpha: isDark ? 0.24 : 0.85),
                            width: 0.95,
                          )
                        : null,
                    boxShadow: useGlass
                        ? [
                            BoxShadow(
                              color: theme.colorScheme.primary.withValues(
                                alpha: isDark ? 0.20 : 0.14,
                              ),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                ),
              ),

              // Tap Targets & Visible Labels
              Row(
                children: List.generate(_items.length, (index) {
                  final item = _items[index];
                  final isSelected = index == currentIndex;

                  return Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(9999),
                      onTap: () => onTap(index),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedScale(
                              scale: isSelected ? 1.06 : 0.96,
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                isSelected
                                    ? item.activeIcon
                                    : item.inactiveIcon,
                                size: isSelected ? 21 : 19,
                                color: isSelected
                                    ? activeTextColor
                                    : inactiveTextColor,
                              ),
                            ),
                            const SizedBox(height: 2.5),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: appearance.enhancedTypographyUi
                                    ? AppTypography.bodyFontFamily
                                    : null,
                                fontSize: isSelected ? 10.5 : 10.0,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? activeTextColor
                                    : inactiveTextColor,
                                letterSpacing: appearance.enhancedTypographyUi
                                    ? (isSelected ? 0.05 : 0.12)
                                    : (isSelected ? -0.1 : 0.0),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          );
        },
      ),
    );

    return Container(
      height: 62,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9999),
        boxShadow: useGlass
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.09),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(
                    alpha: isDark ? 0.14 : 0.08,
                  ),
                  blurRadius: 26,
                  offset: const Offset(0, 6),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9999),
        child: useGlass
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                child: navContent,
              )
            : navContent,
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData activeIcon;
  final IconData inactiveIcon;

  const _NavItem({
    required this.label,
    required this.activeIcon,
    required this.inactiveIcon,
  });
}
