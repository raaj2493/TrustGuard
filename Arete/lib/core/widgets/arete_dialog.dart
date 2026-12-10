import 'package:flutter/material.dart';
import '../theme/arete_surface.dart';
import 'arete_button.dart';

class AreteDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback onConfirm;
  final VoidCallback? onCancel;
  final bool isDestructive;

  const AreteDialog({
    super.key,
    required this.title,
    required this.message,
    required this.onConfirm,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.onCancel,
    this.isDestructive = false,
  });

  static Future<bool?> showConfirmation({
    required BuildContext context,
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    bool isDestructive = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AreteDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        isDestructive: isDestructive,
        onConfirm: () => Navigator.of(ctx).pop(true),
        onCancel: () => Navigator.of(ctx).pop(false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: AreteSurface.frostedGlass(
        context: context,
        radius: 26,
        blurSigma: 20,
        includeSpecularSheen: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          decoration: AreteSurface.cardDecoration(
            context,
            radius: 26,
            backgroundColor: AreteSurface.isGlassEnabled(context)
                ? (isDark
                    ? theme.colorScheme.surfaceContainer.withValues(alpha: 0.84)
                    : theme.colorScheme.surface.withValues(alpha: 0.90))
                : null,
          ),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 10),
                Text(message, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AreteButton(
                      label: cancelLabel,
                      variant: AreteButtonVariant.ghost,
                      onPressed: () {
                        if (onCancel != null) {
                          onCancel!();
                        } else {
                          Navigator.of(context).pop(false);
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    AreteButton(
                      label: confirmLabel,
                      variant: isDestructive
                          ? AreteButtonVariant.danger
                          : AreteButtonVariant.primary,
                      onPressed: onConfirm,
                    ),
                  ],
                ),
              ],
            ),
          ),
      ),
    );
  }
}
