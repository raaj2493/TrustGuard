import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_settings_provider.dart';

class AmbientSoundscapeState {
  final bool isPlaying;
  final String activeSound; // 'ocean', 'rain', 'forest', 'alpha', 'cafe', 'white_noise', 'custom'
  final String? customTrackPath;
  final String? customTrackName;
  final double volume;

  const AmbientSoundscapeState({
    this.isPlaying = false,
    this.activeSound = 'rain',
    this.customTrackPath,
    this.customTrackName,
    this.volume = 0.65,
  });

  bool get isCustom => activeSound == 'custom';

  AmbientSoundscapeState copyWith({
    bool? isPlaying,
    String? activeSound,
    String? customTrackPath,
    String? customTrackName,
    double? volume,
  }) {
    return AmbientSoundscapeState(
      isPlaying: isPlaying ?? this.isPlaying,
      activeSound: activeSound ?? this.activeSound,
      customTrackPath: customTrackPath ?? this.customTrackPath,
      customTrackName: customTrackName ?? this.customTrackName,
      volume: volume ?? this.volume,
    );
  }
}

class AmbientSoundscapeController extends StateNotifier<AmbientSoundscapeState> {
  static const _channel = MethodChannel('com.arete.app/focus_shield');
  static const _kCustomPath = 'ambient_custom_track_path_v1';
  static const _kCustomName = 'ambient_custom_track_name_v1';
  static const _kLastSound = 'ambient_last_sound_v1';

  final SharedPreferences? _prefs;

  AmbientSoundscapeController([this._prefs])
      : super(const AmbientSoundscapeState()) {
    _restoreSavedPreferences();
  }

  void _restoreSavedPreferences() {
    final prefs = _prefs;
    if (prefs == null) return;
    final savedPath = prefs.getString(_kCustomPath);
    final savedName = prefs.getString(_kCustomName);
    final savedSound = prefs.getString(_kLastSound) ?? 'rain';
    var validCustomPath = savedPath;
    if (validCustomPath != null && !kIsWeb) {
      try {
        if (!File(validCustomPath).existsSync()) {
          validCustomPath = null;
        }
      } catch (_) {}
    }
    state = state.copyWith(
      activeSound: (savedSound == 'custom' && validCustomPath == null)
          ? 'rain'
          : savedSound,
      customTrackPath: validCustomPath,
      customTrackName: validCustomPath != null ? savedName : null,
    );
  }

  Future<void> selectSoundscape(String soundType) async {
    state = state.copyWith(activeSound: soundType);
    await _prefs?.setString(_kLastSound, soundType);
    if (state.isPlaying) {
      if (soundType == 'custom' && state.customTrackPath != null) {
        await _playCustomMusic(state.customTrackPath!, state.volume);
      } else {
        await _startNativeSound(soundType, state.volume);
      }
    }
  }

  Future<bool> pickCustomAudioFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'm4a', 'wav', 'aac', 'flac', 'ogg'],
      );
      if (result != null && result.files.single.path != null) {
        final rawPath = result.files.single.path!;
        final name = result.files.single.name;
        var persistentPath = rawPath;

        // Copy picked audio out of volatile Android cache so it stays playable later
        if (!kIsWeb) {
          try {
            final appDir = await getApplicationDocumentsDirectory();
            final ext = name.contains('.') ? '.${name.split('.').last}' : '.mp3';
            final dest = File('${appDir.path}/custom_calm_sound$ext');
            await File(rawPath).copy(dest.path);
            persistentPath = dest.path;
          } catch (e) {
            debugPrint('AmbientSoundscapeController: copy audio fallback: $e');
          }
        }

        await _prefs?.setString(_kCustomPath, persistentPath);
        await _prefs?.setString(_kCustomName, name);
        await _prefs?.setString(_kLastSound, 'custom');

        state = state.copyWith(
          activeSound: 'custom',
          customTrackPath: persistentPath,
          customTrackName: name,
          isPlaying: true,
        );
        await _playCustomMusic(persistentPath, state.volume);
        return true;
      }
    } catch (e) {
      debugPrint('AmbientSoundscapeController: pickCustomAudioFile error: $e');
    }
    return false;
  }

  Future<void> togglePlay() async {
    if (state.isPlaying) {
      await stop();
    } else {
      await play();
    }
  }

  Future<void> play() async {
    state = state.copyWith(isPlaying: true);
    if (state.activeSound == 'custom' && state.customTrackPath != null) {
      await _playCustomMusic(state.customTrackPath!, state.volume);
    } else {
      await _startNativeSound(state.activeSound, state.volume);
    }
  }

  Future<void> stop() async {
    state = state.copyWith(isPlaying: false);
    try {
      await _channel.invokeMethod('stopAmbientSound');
    } catch (_) {}
  }

  Future<void> setVolume(double newVolume) async {
    final clamped = newVolume.clamp(0.0, 1.0);
    state = state.copyWith(volume: clamped);
    try {
      await _channel.invokeMethod('setAmbientVolume', {'volume': clamped});
    } catch (_) {}
  }

  Future<void> _startNativeSound(String type, double volume) async {
    try {
      await _channel.invokeMethod('playAmbientSound', {
        'type': type,
        'volume': volume,
      });
    } catch (_) {}
  }

  Future<void> _playCustomMusic(String filePath, double volume) async {
    try {
      await _channel.invokeMethod('playCustomMusic', {
        'filePath': filePath,
        'volume': volume,
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

final ambientSoundscapeProvider =
    StateNotifierProvider<AmbientSoundscapeController, AmbientSoundscapeState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return AmbientSoundscapeController(prefs);
});
