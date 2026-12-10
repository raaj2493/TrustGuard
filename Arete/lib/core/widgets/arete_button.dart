import 'package:flutter/material.dart';
import '../theme/app_typography.dart';
import '../theme/arete_appearance_theme.dart';

enum AreteButtonVariant { primary, secondary, ghost, danger }

class AreteButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final AreteButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool fullWidth;
  final EdgeInsetsGeometry? padding;

  const AreteButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AreteButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.fullWidth = false,
    this.padding,
  });

  @override
  State<AreteButton> createState() => _AreteButtonState();
}

class _AreteButtonState extends State<AreteButton> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final enhanced = AreteAppearanceTheme.of(context).enhancedTypographyUi;
    final radius = enhanced ? 14.0 : 10.0;

    Color bg;
    Color fg;
    BorderSide borderSide = BorderSide.none;

    switch (widget.variant) {
      case AreteButtonVariant.primary:
        bg = theme.colorScheme.primary;
        fg = theme.colorScheme.onPrimary;
        if (_isHovered) {
          bg = theme.colorScheme.primary.withValues(alpha: 0.85);
        }
        break;
      case AreteButtonVariant.secondary:
        bg = isDark ? theme.colorScheme.surfaceContainer : theme.colorScheme.surface;
        fg = theme.colorScheme.onSurface;
        borderSide = BorderSide(
          color: _isHovered
              ? theme.colorScheme.primary.withValues(alpha: 0.5)
              : (isDark
                  ? theme.colorScheme.outlineVariant.withValues(alpha: enhanced ? 0.48 : 0.4)
                  : theme.colorScheme.outlineVariant),
          width: enhanced ? 0.9 : 1,
        );
        break;
      case AreteButtonVariant.ghost:
        bg = _isHovered
            ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
            : Colors.transparent;
        fg = theme.colorScheme.onSurface;
        break;
      case AreteButtonVariant.danger:
        bg = isDark
            ? theme.colorScheme.errorContainer.withValues(alpha: 0.35)
            : theme.colorScheme.errorContainer.withValues(alpha: 0.55);
        fg = theme.colorScheme.error;
        borderSide = BorderSide(
          color: theme.colorScheme.error.withValues(alpha: 0.5),
          width: enhanced ? 0.9 : 1,
        );
        break;
    }

    final effectivePadding = widget.padding ??
        EdgeInsets.symmetric(
          horizontal: enhanced ? 18 : 16,
          vertical: enhanced ? 12.5 : 12,
        );

    Widget childWidget = Row(
      mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.isLoading) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          ),
          const SizedBox(width: 8),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 18, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: enhanced ? AppTypography.bodyFontFamily : null,
              color: fg,
              fontSize: 14,
              fontWeight: enhanced ? FontWeight.w600 : FontWeight.w500,
              letterSpacing: enhanced ? 0.15 : 0.1,
              height: enhanced ? 1.2 : null,
            ),
          ),
        ),
      ],
    );

    final showPrimaryShadow = widget.onPressed != null &&
        widget.variant == AreteButtonVariant.primary &&
        (enhanced || _isHovered);

    return MouseRegion(
      cursor: widget.onPressed != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() {
        _isHovered = false;
        _isPressed = false;
      }),
      child: GestureDetector(
        onTapDown: widget.onPressed != null ? (_) => setState(() => _isPressed = true) : null,
        onTapUp: widget.onPressed != null ? (_) => setState(() => _isPressed = false) : null,
        onTapCancel: () => setState(() => _isPressed = false),
        child: AnimatedScale(
          scale: _isPressed ? 0.96 : (_isHovered ? 1.01 : 1.0),
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: widget.onPressed == null ? bg.withValues(alpha: 0.5) : bg,
              borderRadius: BorderRadius.circular(radius),
              border: borderSide != BorderSide.none
                  ? Border.fromBorderSide(borderSide)
                  : null,
              boxShadow: showPrimaryShadow
                  ? [
                      BoxShadow(
                        color: bg.withValues(
                          alpha: _isHovered ? 0.26 : (isDark ? 0.22 : 0.18),
                        ),
                        blurRadius: _isHovered ? 12 : 10,
                        offset: Offset(0, _isHovered ? 4 : 3),
                      ),
                    ]
                  : null,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: widget.isLoading ? null : widget.onPressed,
                child: Padding(
                  padding: effectivePadding,
                  child: childWidget,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
