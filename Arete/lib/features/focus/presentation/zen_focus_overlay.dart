import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/utils/formatters.dart';
import 'focus_shield_controller.dart';
import 'focus_timer_controller.dart';
import 'widgets/standby_zen_clock.dart';

/// Minimalist full-screen pure-black (#000000) StandBy-inspired digital Focus clock
/// colored dynamically from the active Areté theme palette and synced with [focusTimerProvider].
class ZenFocusOverlay extends ConsumerStatefulWidget {
  const ZenFocusOverlay({super.key});

  @override
  ConsumerState<ZenFocusOverlay> createState() => _ZenFocusOverlayState();
}

class _ZenFocusOverlayState extends ConsumerState<ZenFocusOverlay> {
  bool _controlsVisible = false;
  bool _deskLandscape = false;
  Timer? _autoHideTimer;

  @override
  void initState() {
    super.initState();
    try {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } catch (_) {}
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    try {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {}
    super.dispose();
  }

  void _toggleControls() {
    setState(() {
      _controlsVisible = !_controlsVisible;
    });
    _resetAutoHideTimer();
  }

  void _hideControlsSoon() {
    _autoHideTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _controlsVisible = false;
    });
  }

  void _resetAutoHideTimer() {
    _autoHideTimer?.cancel();
    if (!_controlsVisible) return;
    _autoHideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  Future<bool> _confirmStrictPause(BuildContext context) async {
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

  @override
  Widget build(BuildContext context) {
    final timerState = ref.watch(focusTimerProvider);
    final timerController = ref.read(focusTimerProvider.notifier);
    final settings = ref.watch(appSettingsProvider);
    final standbyPalette = StandByThemeColors.forPalette(settings.colorPalette);

    final isRunning = timerState.state == TimerState.running;
    final isPaused = timerState.state == TimerState.paused;
    final isCompleted = timerState.state == TimerState.completed;
    final isUltraLocked = isRunning && timerState.isUltraFocusSession;

    final clockText = isCompleted
        ? '00:00'
        : Formatters.formatSeconds(timerState.remainingSeconds);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !timerState.isUltraFocusSession) {
          timerController.closeZenMode();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.black,
          systemNavigationBarColor: Colors.black,
        ),
        child: Material(
          color: const Color(0xFF000000),
          child: GestureDetector(
            key: const Key('zen_tap_surface'),
            behavior: HitTestBehavior.opaque,
            onTap: _toggleControls,
            child: SafeArea(
              child: RotatedBox(
                quarterTurns: _deskLandscape ? 1 : 0,
                child: Stack(
                  children: [
                    // Centered edge-to-edge StandBy theme-colored digital countdown clock
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: _deskLandscape ? 28 : 18,
                          vertical: 24,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Expanded(
                              child: StandByZenClock(
                                key: const Key('zen_clock_text'),
                                formattedTime: clockText,
                                colorPalette: settings.colorPalette,
                                isPaused: isPaused,
                                isCompleted: isCompleted,
                              ),
                            ),
                            if (isCompleted) ...[
                              const SizedBox(height: 12),
                              Text(
                                'SESSION COMPLETE',
                                key: const Key('zen_complete_label'),
                                style: TextStyle(
                                  color: standbyPalette.completeAccent
                                      .withValues(alpha: 0.85),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 2.8,
                                ),
                              ),
                              const SizedBox(height: 64),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // Subtle Ultra Pro Max Lock pill when active inside Zen Mode
                    if (isUltraLocked)
                      Positioned(
                        top: 16,
                        left: 20,
                        right: 20,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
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
                                  size: 13,
                                  color: standbyPalette.completeAccent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'ULTRA PRO MAX LOCK • ZEN',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.9,
                                    color: standbyPalette.completeAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Minimal controls revealed ONLY on intentional tap (or completion)
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: _deskLandscape ? 18 : 30,
                      child: IgnorePointer(
                        ignoring: !(_controlsVisible || isCompleted),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          opacity: (_controlsVisible || isCompleted) ? 1.0 : 0.0,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF111114),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: standbyPalette.completeAccent
                                      .withValues(alpha: 0.28),
                                  width: 1,
                                ),
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (isRunning)
                                    _MinimalZenAction(
                                      key: const Key('zen_pause_button'),
                                      label: 'Pause',
                                      icon: Icons.pause_rounded,
                                      onTap: () async {
                                        final shield = ref.read(
                                          focusShieldProvider,
                                        );
                                        if (shield.isShieldEnabled &&
                                            shield.strictMode) {
                                          final confirmed =
                                              await _confirmStrictPause(
                                                context,
                                              );
                                          if (!confirmed) return;
                                        }
                                        await timerController.pause();
                                        _hideControlsSoon();
                                      },
                                    )
                                  else if (isPaused)
                                    _MinimalZenAction(
                                      key: const Key('zen_resume_button'),
                                      label: 'Resume',
                                      icon: Icons.play_arrow_rounded,
                                      emphasized: true,
                                      accentColor: standbyPalette.completeAccent,
                                      onTap: () async {
                                        await timerController.resume();
                                        _hideControlsSoon();
                                      },
                                    )
                                  else if (!isCompleted)
                                    _MinimalZenAction(
                                      key: const Key('zen_start_button'),
                                      label: 'Start',
                                      icon: Icons.play_arrow_rounded,
                                      emphasized: true,
                                      accentColor: standbyPalette.completeAccent,
                                      onTap: () async {
                                        await timerController.start();
                                        _hideControlsSoon();
                                      },
                                    ),
                                  _MinimalZenAction(
                                    key: const Key('zen_rotate_button'),
                                    label: _deskLandscape ? 'Portrait' : 'StandBy',
                                    icon: Icons.screen_rotation_rounded,
                                    onTap: () {
                                      setState(() {
                                        _deskLandscape = !_deskLandscape;
                                      });
                                      _resetAutoHideTimer();
                                    },
                                  ),
                                  if (isUltraLocked)
                                    _MinimalZenAction(
                                      key: const Key('zen_reset_button'),
                                      label: 'Reset',
                                      icon: Icons.stop_circle_outlined,
                                      onTap: () async {
                                        final confirmed =
                                            await _confirmResetSession(context);
                                        if (!confirmed) return;
                                        await timerController.reset();
                                        _hideControlsSoon();
                                      },
                                    )
                                  else
                                    _MinimalZenAction(
                                      key: const Key('zen_exit_button'),
                                      label: 'Exit Zen Mode',
                                      icon: Icons.close_rounded,
                                      onTap: () => timerController.closeZenMode(),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MinimalZenAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool emphasized;
  final Color accentColor;

  const _MinimalZenAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.emphasized = false,
    this.accentColor = const Color(0xFFFFFFFF),
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: emphasized ? accentColor : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: emphasized
                  ? const Color(0xFF000000)
                  : const Color(0xE6FFFFFF),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: emphasized
                    ? const Color(0xFF000000)
                    : const Color(0xE6FFFFFF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
