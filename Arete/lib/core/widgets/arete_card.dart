import 'package:flutter/material.dart';
import '../theme/arete_surface.dart';
import '../theme/movie_edition_theme.dart';
import '../theme/scenic_theme_extension.dart';

class AreteCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderRadius;
  final bool hoverEffect;

  const AreteCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = 16.0,
    this.hoverEffect = true,
  });

  @override
  State<AreteCard> createState() => _AreteCardState();
}

class _AreteCardState extends State<AreteCard> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveRadius = widget.borderRadius;
    final isMovieGlass =
        theme.extension<MovieEditionTheme>()?.glassSurfaces ?? false;
    final hasScenicGlass =
        theme.extension<ScenicThemeExtension>()?.glassSurfaces ?? false;

    final baseDecoration = AreteSurface.cardDecoration(
      context,
      radius: effectiveRadius,
      backgroundColor: widget.backgroundColor,
      borderColor: widget.borderColor,
      elevated: true,
    );
    final hoveredBorder = theme.colorScheme.primary.withValues(alpha: 0.42);

    Widget content = Padding(
      padding: widget.padding ?? const EdgeInsets.all(16.0),
      child: widget.child,
    );

    if (widget.onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(effectiveRadius),
          onHighlightChanged: (pressed) {
            if (_isPressed != pressed) {
              setState(() => _isPressed = pressed);
            }
          },
          onTap: widget.onTap,
          child: content,
        ),
      );
    }

    final canHover = widget.hoverEffect && widget.onTap != null;

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      margin: widget.margin,
      transform: canHover && _isHovered
          ? Matrix4.translationValues(0.0, -2.0, 0.0)
          : Matrix4.identity(),
      decoration: canHover && _isHovered
          ? baseDecoration.copyWith(
              border: Border.all(color: hoveredBorder, width: 1.05),
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(alpha: 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            )
          : baseDecoration,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(effectiveRadius),
        child: content,
      ),
    );

    final interactive = widget.onTap == null
        ? card
        : AnimatedScale(
            scale: _isPressed ? 0.985 : 1.0,
            duration: const Duration(milliseconds: 130),
            curve: Curves.easeOutCubic,
            child: card,
          );

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: canHover ? (_) => setState(() => _isHovered = true) : null,
      onExit: canHover ? (_) => setState(() => _isHovered = false) : null,
      child: AreteSurface.frostedGlass(
        context: context,
        radius: effectiveRadius,
        blurSigma: (isMovieGlass || hasScenicGlass) ? 24 : 22,
        child: interactive,
      ),
    );
  }
}
