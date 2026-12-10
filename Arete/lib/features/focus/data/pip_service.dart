import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/router/app_router.dart';

final pipServiceProvider = Provider<PipService>((ref) {
  return PipService();
});

final pipModeProvider = StateNotifierProvider<PipModeNotifier, bool>((ref) {
  return PipModeNotifier(ref.watch(pipServiceProvider));
});

/// Service controlling the Native Android WindowManager Floating Overlay Pill.
class PipService {
  static const MethodChannel _channel = MethodChannel('com.arete.app/pip');

  PipService();

  bool get isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> isPipSupported() async {
    if (!isAndroid) return false;
    try {
      final bool? supported = await _channel.invokeMethod<bool>('isOverlaySupported');
      return supported ?? false;
    } catch (e) {
      debugPrint('PipService: isPipSupported error: $e');
      return false;
    }
  }

  Future<bool> hasOverlayPermission() async {
    if (!isAndroid) return false;
    try {
      final bool? hasPerm = await _channel.invokeMethod<bool>('hasOverlayPermission');
      return hasPerm ?? false;
    } catch (e) {
      debugPrint('PipService: hasOverlayPermission error: $e');
      return false;
    }
  }

  Future<void> requestOverlayPermission() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (e) {
      debugPrint('PipService: requestOverlayPermission error: $e');
    }
  }

  Future<bool> isPipMode() async {
    if (!isAndroid) return false;
    try {
      final bool? inPip = await _channel.invokeMethod<bool>('isPipMode');
      return inPip ?? false;
    } catch (e) {
      debugPrint('PipService: isPipMode error: $e');
      return false;
    }
  }

  Future<bool> enterPip({
    int? remainingSeconds,
    int? totalSeconds,
    bool? isRunning,
    bool? isBreak,
  }) async {
    if (!isAndroid) return false;
    try {
      final bool? ok = await _channel.invokeMethod<bool>('showOverlay', {
        if (remainingSeconds != null) 'remainingSeconds': remainingSeconds,
        if (totalSeconds != null) 'totalSeconds': totalSeconds,
        if (isRunning != null) 'isRunning': isRunning,
        if (isBreak != null) 'isBreak': isBreak,
      });
      return ok ?? false;
    } catch (e) {
      debugPrint('PipService: enterPip error: $e');
      return false;
    }
  }

  Future<void> updateOverlay({
    required int remainingSeconds,
    int? totalSeconds,
    required bool isRunning,
    required bool isBreak,
  }) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('updateOverlay', {
        'remainingSeconds': remainingSeconds,
        if (totalSeconds != null) 'totalSeconds': totalSeconds,
        'isRunning': isRunning,
        'isBreak': isBreak,
      });
    } catch (e) {
      debugPrint('PipService: updateOverlay error: $e');
    }
  }

  Future<void> setAutoEnterEnabled(bool enabled) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('setAutoEnterEnabled', {'enabled': enabled});
    } catch (e) {
      debugPrint('PipService: setAutoEnterEnabled error: $e');
    }
  }

  Future<void> exitPip() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('exitPip');
    } catch (e) {
      debugPrint('PipService: exitPip error: $e');
    }
  }

  static String _colorToHex(Color color) {
    final argb = color.toARGB32();
    final rgb = argb & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Future<void> syncOverlayTheme({
    required Color backgroundCanvas,
    required Color surfaceCard,
    required Color surfaceSubtle,
    required Color primaryAccent,
    required Color primaryContainer,
    required Color textPrimary,
    required Color textSecondary,
    required Color hairlineDivider,
    required double overlayOpacity,
    required double blockCardOpacity,
    required String blockCustomText,
    required String blockTextPosition,
    required double blockTextSizeSp,
    required bool isDark,
  }) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('syncOverlayTheme', {
        'backgroundCanvas': _colorToHex(backgroundCanvas),
        'surfaceCard': _colorToHex(surfaceCard),
        'surfaceSubtle': _colorToHex(surfaceSubtle),
        'primaryAccent': _colorToHex(primaryAccent),
        'primaryContainer': _colorToHex(primaryContainer),
        'textPrimary': _colorToHex(textPrimary),
        'textSecondary': _colorToHex(textSecondary),
        'hairlineDivider': _colorToHex(hairlineDivider),
        'overlayOpacity': overlayOpacity.clamp(0.40, 1.0),
        'blockCardOpacity': blockCardOpacity.clamp(0.0, 1.0),
        'blockCustomText': blockCustomText,
        'blockTextPosition': blockTextPosition,
        'blockTextSizeSp': blockTextSizeSp.clamp(12.0, 28.0),
        'isDark': isDark,
      });
    } catch (e) {
      debugPrint('PipService: syncOverlayTheme error: $e');
    }
  }

  void Function(double opacity)? _onOverlayOpacityChanged;

  void setOverlayOpacityListener(void Function(double opacity) listener) {
    _onOverlayOpacityChanged = listener;
  }

  void setPipModeHandler(void Function(bool inPip) onPipChanged, [void Function(String action)? onAction]) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onPipModeChanged') {
        final inPip = call.arguments as bool? ?? false;
        onPipChanged(inPip);
      } else if (call.method == 'onOverlayOpacityChanged') {
        final raw = call.arguments;
        final double? opacity = raw is num ? raw.toDouble() : null;
        if (opacity != null) {
          _onOverlayOpacityChanged?.call(opacity.clamp(0.40, 1.0));
        }
      } else if (call.method == 'onOverlayAction') {
        final action = call.arguments as String? ?? '';
        if (action == 'open_focus_view') {
          try {
            appRouter.go('/focus');
          } catch (e) {
            debugPrint('PipService: go to /focus error: $e');
          }
        } else if (action == 'open_motivation_view') {
          try {
            appRouter.go('/more');
            appRouter.push('/more/motivation');
          } catch (e) {
            debugPrint('PipService: go to /more/motivation error: $e');
          }
        }
        onAction?.call(action);
      }
    });
  }
}

class PipModeNotifier extends StateNotifier<bool> {
  final PipService _service;

  PipModeNotifier(this._service) : super(false) {
    _init();
  }

  Future<void> _init() async {
    _service.setPipModeHandler((inPip) {
      if (mounted) {
        state = inPip;
      }
    });
    final current = await _service.isPipMode();
    if (mounted) {
      state = current;
    }
  }

  void setPipMode(bool inPip) {
    state = inPip;
  }
}
