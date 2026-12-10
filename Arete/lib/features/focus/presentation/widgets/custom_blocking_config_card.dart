import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/app_settings_provider.dart';
import '../../../../core/theme/arete_surface.dart';
import '../../../../core/widgets/arete_card.dart';
import '../custom_blocking_controller.dart';

/// Unified Custom Blocking Screen configuration card allowing users to switch
/// between the Normal/default blocking screen and a Custom Photo or Video
/// from their gallery across BOTH Focus Session blocking and Digital Wellbeing blocking.
class CustomBlockingConfigCard extends ConsumerWidget {
  final bool isLocked;
  final bool compact;

  const CustomBlockingConfigCard({
    super.key,
    this.isLocked = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final config = ref.watch(customBlockingProvider);
    final notifier = ref.read(customBlockingProvider.notifier);

    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: AreteSurface.iconSquircle(context, radius: 11),
              child: Icon(
                config.isVideo
                    ? Icons.smart_display_rounded
                    : Icons.wallpaper_rounded,
                size: 20,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Custom App Blocking Screen',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Applies to Focus Sessions & Digital Wellbeing blocks',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Switch.adaptive(
              key: const ValueKey('toggle_custom_blocking_screen'),
              value: config.enabled,
              onChanged: isLocked
                  ? null
                  : (val) => notifier.setEnabled(val),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Explicit Normal vs Custom Mode Selector Pills
        Row(
          children: [
            Expanded(
              child: _ModeChoicePill(
                key: const ValueKey('blocking_mode_normal_btn'),
                icon: Icons.shield_outlined,
                label: 'Normal Screen',
                selected: !config.enabled,
                onTap: isLocked ? null : () => notifier.setEnabled(false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ModeChoicePill(
                key: const ValueKey('blocking_mode_custom_btn'),
                icon: Icons.perm_media_outlined,
                label: 'Custom Screen',
                selected: config.enabled,
                onTap: isLocked ? null : () => notifier.setEnabled(true),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Media Status / Preview Strip
        if (config.hasMedia) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: AreteSurface.innerTileDecoration(
              context,
              radius: 14,
              highlighted: config.enabled,
            ),
            child: Row(
              children: [
                _buildMediaThumbnail(context, config),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              config.isVideo ? 'GALLERY VIDEO' : 'GALLERY PHOTO',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              config.enabled ? 'Active' : 'Paused (Normal Active)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: config.enabled
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        config.fileName ?? 'Custom gallery media',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey('clear_custom_blocking_media_btn'),
                  tooltip: 'Remove custom media',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: theme.colorScheme.error,
                  ),
                  onPressed: isLocked ? null : () => notifier.clearMedia(),
                ),
              ],
            ),
          ),
          if (config.isVideo) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      config.videoMuted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Play Video Sound When Blocked',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Switch.adaptive(
                  key: const ValueKey('toggle_custom_blocking_video_sound'),
                  value: !config.videoMuted,
                  onChanged: isLocked
                      ? null
                      : (playSound) => notifier.setVideoMuted(!playSound),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
        ] else if (config.enabled) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: AreteSurface.innerTileDecoration(context, radius: 12),
            child: Text(
              'Select a photo or video from your gallery below. Until selected, the default blocking screen remains active.',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Gallery Picker Buttons (Photo & Video)
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                key: const ValueKey('pick_custom_block_photo_btn'),
                onPressed: (isLocked || config.isBusy)
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.maybeOf(context);
                        final ok = await notifier.pickPhotoFromGallery();
                        if (ok) {
                          messenger?.showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Custom blocking photo updated ✨',
                              ),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.photo_library_outlined, size: 17),
                label: const Text(
                  'Select Photo',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonalIcon(
                key: const ValueKey('pick_custom_block_video_btn'),
                onPressed: (isLocked || config.isBusy)
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.maybeOf(context);
                        final ok = await notifier.pickVideoFromGallery();
                        if (ok) {
                          messenger?.showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Custom blocking video updated ✨',
                              ),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.video_library_outlined, size: 17),
                label: const Text(
                  'Select Video',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Divider(
          height: 1,
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
        ),
        const SizedBox(height: 12),
        const _BlockOverlayHudCustomizer(),
      ],
    );

    if (compact) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: AreteSurface.innerTileDecoration(context, radius: 18),
        child: content,
      );
    }

    return AreteCard(
      padding: const EdgeInsets.all(16),
      child: content,
    );
  }

  Widget _buildMediaThumbnail(BuildContext context, CustomBlockingConfig cfg) {
    final theme = Theme.of(context);
    if (!kIsWeb &&
        cfg.isPhoto &&
        cfg.filePath != null &&
        File(cfg.filePath!).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(cfg.filePath!),
          width: 46,
          height: 46,
          cacheWidth: 160,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallbackThumb(theme, isVideo: false),
        ),
      );
    }
    return _fallbackThumb(theme, isVideo: cfg.isVideo);
  }

  Widget _fallbackThumb(ThemeData theme, {required bool isVideo}) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        isVideo ? Icons.play_circle_fill_rounded : Icons.image_rounded,
        color: theme.colorScheme.onPrimaryContainer,
        size: 24,
      ),
    );
  }
}

class _ModeChoicePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _ModeChoicePill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
            width: selected ? 1.4 : 0.9,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? theme.colorScheme.onPrimaryContainer
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BlockOverlayHudCustomizer extends ConsumerWidget {
  const _BlockOverlayHudCustomizer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final appSettings = ref.watch(appSettingsProvider);
    final appSettingsNotifier = ref.read(appSettingsProvider.notifier);

    final cardOpacity = appSettings.blockCardOpacity.clamp(0.0, 1.0);
    final opacityPercent = (cardOpacity * 100).round();
    final textSizeSp = appSettings.blockTextSizeSp.clamp(12.0, 28.0);
    final isAbove = appSettings.blockTextPosition != 'below';

    Widget buildBadge(String text) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: cs.primaryContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: cs.primary,
          ),
        ),
      );
    }

    Widget buildPosChip(String label, bool selected, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? cs.primaryContainer
                  : cs.onSurface.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? cs.primary : Colors.transparent,
              ),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? cs.primary : cs.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final sliderThemeData = SliderTheme.of(context).copyWith(
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      activeTrackColor: cs.primary,
      inactiveTrackColor: cs.primary.withValues(alpha: 0.18),
      thumbColor: cs.primary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.opacity_rounded,
              size: 16,
              color: cs.onSurface.withValues(alpha: 0.65),
            ),
            const SizedBox(width: 6),
            Text(
              'Overlay HUD & Transparency',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 1. Custom Motivational Text Input
        TextFormField(
          initialValue: appSettings.blockCustomText,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          style: theme.textTheme.bodyMedium,
          decoration: InputDecoration(
            hintText: 'Lock in. Future you is watching.',
            labelText: 'Custom Motivational Text',
            isDense: true,
            filled: true,
            fillColor: cs.onSurface.withValues(alpha: 0.04),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: cs.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: cs.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.primary, width: 1.4),
            ),
          ),
          onChanged: appSettingsNotifier.setBlockCustomText,
        ),
        const SizedBox(height: 12),

        // 2. Text Position Toggle (Above / Below Timer)
        Text(
          'Text Position',
          style: theme.textTheme.labelMedium?.copyWith(
            color: cs.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            buildPosChip(
              'Above Timer',
              isAbove,
              () => appSettingsNotifier.setBlockTextPosition('above'),
            ),
            const SizedBox(width: 8),
            buildPosChip(
              'Below Timer',
              !isAbove,
              () => appSettingsNotifier.setBlockTextPosition('below'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. Custom Text Size Slider (12sp - 28sp)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Custom Text Size',
              style: theme.textTheme.labelMedium?.copyWith(
                color: cs.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            buildBadge('${textSizeSp.round()}sp'),
          ],
        ),
        SliderTheme(
          data: sliderThemeData,
          child: Slider(
            min: 12.0,
            max: 28.0,
            divisions: 16,
            value: textSizeSp,
            onChanged: appSettingsNotifier.setBlockTextSizeSp,
          ),
        ),

        // 4. HUD Background Transparency / Opacity Slider (0% - 100%)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'HUD Background Opacity',
              style: theme.textTheme.labelMedium?.copyWith(
                color: cs.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            buildBadge('$opacityPercent%'),
          ],
        ),
        SliderTheme(
          data: sliderThemeData,
          child: Slider(
            min: 0.0,
            max: 1.0,
            value: cardOpacity,
            onChanged: appSettingsNotifier.setBlockCardOpacity,
          ),
        ),
      ],
    );
  }
}
