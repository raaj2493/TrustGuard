import 'package:flutter/material.dart';
import '../theme/arete_surface.dart';

/// Smooth pulsing frosted-glass skeleton list used during initial native scans
/// so the UI looks refined and calm rather than flashing raw spinners or "Setup".
class AreteGlassShimmerList extends StatefulWidget {
  final int itemCount;
  final double itemHeight;
  final bool compact;

  const AreteGlassShimmerList({
    super.key,
    this.itemCount = 3,
    this.itemHeight = 52,
    this.compact = false,
  });

  @override
  State<AreteGlassShimmerList> createState() => _AreteGlassShimmerListState();
}

class _AreteGlassShimmerListState extends State<AreteGlassShimmerList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final onSurface = theme.colorScheme.onSurface;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final pulse = 0.45 + (_controller.value * 0.45);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(widget.itemCount, (index) {
            final gap = widget.compact ? 6.0 : 8.0;
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == widget.itemCount - 1 ? 0 : gap,
              ),
              child: Container(
                height: widget.itemHeight,
                padding: EdgeInsets.symmetric(
                  horizontal: widget.compact ? 10 : 12,
                  vertical: widget.compact ? 6 : 8,
                ),
                decoration: AreteSurface.innerTileDecoration(
                  context,
                  radius: widget.compact ? 13 : 15,
                ),
                child: Row(
                  children: [
                    Container(
                      width: widget.compact ? 28 : 34,
                      height: widget.compact ? 28 : 34,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        color: primary.withValues(
                          alpha: (isDark ? 0.20 : 0.14) * pulse,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FractionallySizedBox(
                            widthFactor: index.isEven ? 0.62 : 0.48,
                            child: Container(
                              height: widget.compact ? 9 : 11,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: onSurface.withValues(
                                  alpha: (isDark ? 0.16 : 0.10) * pulse,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          FractionallySizedBox(
                            widthFactor: index.isEven ? 0.36 : 0.42,
                            child: Container(
                              height: 7,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: onSurface.withValues(
                                  alpha: (isDark ? 0.10 : 0.065) * pulse,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 44,
                      height: widget.compact ? 20 : 24,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: primary.withValues(
                          alpha: (isDark ? 0.16 : 0.10) * pulse,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
