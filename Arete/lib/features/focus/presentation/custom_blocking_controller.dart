import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../data/focus_shield_service.dart';

class CustomBlockingConfig {
  final bool enabled;
  final String mediaType; // 'none', 'photo', 'video'
  final String? filePath;
  final String? fileName;
  final bool videoMuted;
  final bool isBusy;

  const CustomBlockingConfig({
    this.enabled = false,
    this.mediaType = 'none',
    this.filePath,
    this.fileName,
    this.videoMuted = false,
    this.isBusy = false,
  });

  bool get hasMedia =>
      (mediaType == 'photo' || mediaType == 'video') &&
      filePath != null &&
      filePath!.isNotEmpty;

  bool get isPhoto => mediaType == 'photo' && hasMedia;
  bool get isVideo => mediaType == 'video' && hasMedia;

  /// Active custom screen is rendered when enabled AND media is selected.
  bool get isCustomScreenActive => enabled && hasMedia;

  CustomBlockingConfig copyWith({
    bool? enabled,
    String? mediaType,
    String? filePath,
    bool clearFilePath = false,
    String? fileName,
    bool clearFileName = false,
    bool? videoMuted,
    bool? isBusy,
  }) {
    return CustomBlockingConfig(
      enabled: enabled ?? this.enabled,
      mediaType: mediaType ?? this.mediaType,
      filePath: clearFilePath ? null : (filePath ?? this.filePath),
      fileName: clearFileName ? null : (fileName ?? this.fileName),
      videoMuted: videoMuted ?? this.videoMuted,
      isBusy: isBusy ?? this.isBusy,
    );
  }

  factory CustomBlockingConfig.fromMap(Map<String, dynamic> map) {
    return CustomBlockingConfig(
      enabled: map['enabled'] == true,
      mediaType: (map['mediaType'] as String?) ?? 'none',
      filePath: map['filePath'] as String?,
      fileName: map['fileName'] as String?,
      videoMuted: map['videoMuted'] == true,
      isBusy: false,
    );
  }
}

class CustomBlockingNotifier extends StateNotifier<CustomBlockingConfig> {
  static const _keyEnabled = 'custom_block_fallback_enabled';
  static const _keyType = 'custom_block_fallback_type';
  static const _keyPath = 'custom_block_fallback_path';
  static const _keyName = 'custom_block_fallback_name';
  static const _keyMuted = 'custom_block_fallback_muted';

  final FocusShieldService _service;
  final SharedPreferences? _prefs;
  final Ref _ref;

  CustomBlockingNotifier(this._service, this._prefs, this._ref)
      : super(
          CustomBlockingConfig(
            enabled: _prefs?.getBool(_keyEnabled) ??
                _ref.read(appSettingsProvider).customBlockingEnabled,
            mediaType: _prefs?.getString(_keyType) ?? 'none',
            filePath: _prefs?.getString(_keyPath),
            fileName: _prefs?.getString(_keyName),
            videoMuted: _prefs?.getBool(_keyMuted) ?? false,
          ),
        ) {
    refresh();
  }

  Future<void> refresh() async {
    final map = await _service.getCustomBlockingConfig();
    if (!mounted) return;
    if (map != null) {
      final parsed = CustomBlockingConfig.fromMap(map);
      state = parsed;
      await _persistMirror(parsed);
      await _syncAppSettingsToggle(parsed.enabled);
    }
  }

  Future<void> setEnabled(bool enabled) async {
    state = state.copyWith(enabled: enabled);
    await _persistMirror(state);
    await _syncAppSettingsToggle(enabled);
    final updated = await _service.setCustomBlockingEnabled(enabled);
    if (mounted && updated != null) {
      state = CustomBlockingConfig.fromMap(updated);
      await _persistMirror(state);
    }
  }

  Future<void> setVideoMuted(bool muted) async {
    state = state.copyWith(videoMuted: muted);
    await _persistMirror(state);
    final updated = await _service.setCustomBlockingMuted(muted);
    if (mounted && updated != null) {
      state = CustomBlockingConfig.fromMap(updated);
      await _persistMirror(state);
    }
  }

  Future<bool> pickPhotoFromGallery() async {
    if (state.isBusy) return false;
    state = state.copyWith(isBusy: true);
    try {
      final map = await _service.pickCustomBlockingPhoto();
      if (map != null) {
        final next = CustomBlockingConfig.fromMap(map);
        if (mounted) state = next;
        await _persistMirror(next);
        await _syncAppSettingsToggle(next.enabled);
        return next.isPhoto;
      }

      // Non-Android / desktop fallback via FilePicker
      if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android) {
        final res = await FilePicker.pickFiles(type: FileType.image);
        final file = res?.files.firstOrNull;
        if (file?.path != null) {
          final next = CustomBlockingConfig(
            enabled: true,
            mediaType: 'photo',
            filePath: file!.path,
            fileName: file.name,
            videoMuted: state.videoMuted,
          );
          if (mounted) state = next;
          await _persistMirror(next);
          await _syncAppSettingsToggle(true);
          return true;
        }
      }
    } finally {
      if (mounted && state.isBusy) {
        state = state.copyWith(isBusy: false);
      }
    }
    return false;
  }

  Future<bool> pickVideoFromGallery() async {
    if (state.isBusy) return false;
    state = state.copyWith(isBusy: true);
    try {
      final map = await _service.pickCustomBlockingVideo();
      if (map != null) {
        final next = CustomBlockingConfig.fromMap(map);
        if (mounted) state = next;
        await _persistMirror(next);
        await _syncAppSettingsToggle(next.enabled);
        return next.isVideo;
      }

      if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android) {
        final res = await FilePicker.pickFiles(type: FileType.video);
        final file = res?.files.firstOrNull;
        if (file?.path != null) {
          final next = CustomBlockingConfig(
            enabled: true,
            mediaType: 'video',
            filePath: file!.path,
            fileName: file.name,
            videoMuted: state.videoMuted,
          );
          if (mounted) state = next;
          await _persistMirror(next);
          await _syncAppSettingsToggle(true);
          return true;
        }
      }
    } finally {
      if (mounted && state.isBusy) {
        state = state.copyWith(isBusy: false);
      }
    }
    return false;
  }

  /// Helper used in tests or direct file configuration.
  Future<void> setLocalMediaForTesting({
    required String mediaType,
    required String filePath,
    String? fileName,
    bool enabled = true,
  }) async {
    final next = CustomBlockingConfig(
      enabled: enabled,
      mediaType: mediaType,
      filePath: filePath,
      fileName: fileName ?? filePath.split(RegExp(r'[/\\]')).last,
      videoMuted: state.videoMuted,
    );
    state = next;
    await _persistMirror(next);
    await _syncAppSettingsToggle(enabled);
  }

  Future<void> clearMedia() async {
    final updated = await _service.clearCustomBlockingMedia();
    final next = updated != null
        ? CustomBlockingConfig.fromMap(updated)
        : const CustomBlockingConfig(enabled: false, mediaType: 'none');
    if (mounted) state = next;
    await _persistMirror(next);
    await _syncAppSettingsToggle(false);
  }

  Future<void> _persistMirror(CustomBlockingConfig cfg) async {
    await _prefs?.setBool(_keyEnabled, cfg.enabled);
    await _prefs?.setString(_keyType, cfg.mediaType);
    if (cfg.filePath != null) {
      await _prefs?.setString(_keyPath, cfg.filePath!);
    } else {
      await _prefs?.remove(_keyPath);
    }
    if (cfg.fileName != null) {
      await _prefs?.setString(_keyName, cfg.fileName!);
    } else {
      await _prefs?.remove(_keyName);
    }
    await _prefs?.setBool(_keyMuted, cfg.videoMuted);
  }

  Future<void> _syncAppSettingsToggle(bool enabled) async {
    if (_ref.read(appSettingsProvider).customBlockingEnabled != enabled) {
      await _ref
          .read(appSettingsProvider.notifier)
          .setCustomBlockingEnabled(enabled);
    }
  }
}

final customBlockingProvider =
    StateNotifierProvider<CustomBlockingNotifier, CustomBlockingConfig>((ref) {
  final service = ref.watch(focusShieldServiceProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  return CustomBlockingNotifier(service, prefs, ref);
});
