import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/stress_relief_provider.dart';

/// Renders an organic theme-reactive sacred lotus & orbital particle aura that
/// blooms open on inhale and folds gently inward on exhale.
class SacredBreathingPainter extends CustomPainter {
  const SacredBreathingPainter({
    required this.scaleProgress,
    required this.orbitAngle,
    required this.phaseFraction,
    required this.isRunning,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  /// Current normalized breath expansion from 0.42 (empty) to 1.0 (full).
  final double scaleProgress;
  final double orbitAngle;
  final double phaseFraction;
  final bool isRunning;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) * 0.46;
    final norm = ((scaleProgress - 0.40) / 0.60).clamp(0.0, 1.0);

    // 1. Soft atmospheric radial aura
    final auraRadius = maxRadius * (0.78 + 0.34 * norm);
    final auraPaint = Paint()
      ..shader = ui.Gradient.radial(
        center,
        auraRadius,
        [
          primary.withValues(alpha: isRunning ? 0.34 : 0.18),
          secondary.withValues(alpha: isRunning ? 0.16 : 0.08),
          Colors.transparent,
        ],
        const [0.0, 0.58, 1.0],
      );
    canvas.drawCircle(center, auraRadius, auraPaint);

    // 2. Outer guide ring & active breath arc
    final ringRadius = maxRadius * 0.96;
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = primary.withValues(alpha: 0.22),
    );
    if (isRunning) {
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.2
        ..color = primary.withValues(alpha: 0.85);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringRadius),
        -math.pi / 2,
        2 * math.pi * phaseFraction.clamp(0.0, 1.0),
        false,
        arcPaint,
      );
    }

    // 3. Harmonic 8-petal translucent lotus geometry
    const petalCount = 8;
    final petalDistance = maxRadius * (0.18 + 0.24 * norm);
    final petalRadius = maxRadius * (0.28 + 0.18 * norm);
    for (var i = 0; i < petalCount; i++) {
      final angle = orbitAngle + (i * 2 * math.pi / petalCount);
      final petalCenter = Offset(
        center.dx + math.cos(angle) * petalDistance,
        center.dy + math.sin(angle) * petalDistance,
      );
      final petalColor = i.isEven ? primary : secondary;
      canvas.drawCircle(
        petalCenter,
        petalRadius,
        Paint()
          ..color = petalColor.withValues(alpha: isRunning ? 0.14 : 0.09)
          ..blendMode = BlendMode.plus,
      );
      canvas.drawCircle(
        petalCenter,
        petalRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = petalColor.withValues(alpha: 0.24),
      );
    }

    // 4. Orbital breath fireflies around the halo
    const particleCount = 12;
    for (var i = 0; i < particleCount; i++) {
      final a = -orbitAngle * 1.4 + (i * 2 * math.pi / particleCount);
      final r = maxRadius * (0.64 + 0.22 * norm) + math.sin(orbitAngle * 3 + i) * 4;
      final pt = Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r);
      final pRadius = (i % 3 == 0) ? 2.6 : 1.7;
      canvas.drawCircle(
        pt,
        pRadius,
        Paint()
          ..color = (i.isEven ? tertiary : primary)
              .withValues(alpha: isRunning ? 0.65 : 0.30),
      );
    }

    // 5. Inner luminous breathing core
    final coreRadius = maxRadius * (0.36 + 0.24 * norm);
    final corePaint = Paint()
      ..shader = ui.Gradient.radial(
        center,
        coreRadius,
        [
          primary.withValues(alpha: 0.96),
          Color.lerp(primary, secondary, 0.45)!.withValues(alpha: 0.88),
        ],
      );
    canvas.drawCircle(center, coreRadius, corePaint);
    canvas.drawCircle(
      center,
      coreRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.28),
    );
  }

  @override
  bool shouldRepaint(covariant SacredBreathingPainter oldDelegate) =>
      oldDelegate.scaleProgress != scaleProgress ||
      oldDelegate.orbitAngle != orbitAngle ||
      oldDelegate.phaseFraction != phaseFraction ||
      oldDelegate.isRunning != isRunning ||
      oldDelegate.primary != primary;
}

/// Animated particle burst & upward wind wisps painted while shredding an anxious thought.
class ThoughtDissolvePainter extends CustomPainter {
  const ThoughtDissolvePainter({
    required this.progress,
    required this.primary,
    required this.secondary,
  });

  final double progress;
  final Color primary;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;

    const particleCount = 34;
    for (var i = 0; i < particleCount; i++) {
      final seedX = ((i * 73) % 100) / 100.0;
      final seedY = ((i * 41) % 100) / 100.0;
      final drift = math.sin(progress * math.pi * 2 + i) * 26 * progress;
      final x = size.width * seedX + drift;
      final y = size.height * (0.25 + 0.65 * seedY) - (progress * 90 + (i % 5) * 10);
      final alpha = (1.0 - progress).clamp(0.0, 1.0) * 0.85;
      final radius = (2.0 + (i % 4)) * (1.0 - progress * 0.55);

      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = (i.isEven ? primary : secondary).withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant ThoughtDissolvePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.primary != primary;
}

/// Interactive aurora surface & ripples following user touch points in the Sanctuary.
class AuroraTouchPainter extends CustomPainter {
  const AuroraTouchPainter({
    required this.progress,
    required this.active,
    required this.origin,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  final double progress;
  final bool active;
  final Offset? origin;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  @override
  void paint(Canvas canvas, Size size) {
    final center = origin ?? Offset(size.width / 2, size.height / 2);
    final maxR = math.max(size.width, size.height) * 0.78;

    // Subtle slow background aurora glow
    final bgGlow = Paint()
      ..shader = ui.Gradient.radial(
        center,
        maxR * (active ? 0.85 : 0.45),
        [
          primary.withValues(alpha: active ? 0.28 : 0.14),
          secondary.withValues(alpha: active ? 0.14 : 0.05),
          Colors.transparent,
        ],
        const [0.0, 0.55, 1.0],
      );
    canvas.drawRect(Offset.zero & size, bgGlow);

    if (!active) {
      canvas.drawCircle(
        center,
        46,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = primary.withValues(alpha: 0.34),
      );
      return;
    }

    for (var i = 0; i < 4; i++) {
      final t = (progress + i / 4.0) % 1.0;
      final r = 16 + maxR * t;
      final alpha = (1.0 - t) * 0.42;
      final color = switch (i % 3) {
        0 => primary,
        1 => secondary,
        _ => tertiary,
      };
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2 - 2.2 * t
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant AuroraTouchPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.active != active ||
      oldDelegate.origin != origin ||
      oldDelegate.primary != primary;
}

/// Smooth dual-curve 14-day Stress & Overthinking trend graph for long-term tracking.
class StressTrendChartPainter extends CustomPainter {
  const StressTrendChartPainter({
    required this.points,
    required this.stressColor,
    required this.overthinkingColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<DailyStressChartPoint> points;
  final Color stressColor;
  final Color overthinkingColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 24.0;
    const rightPad = 12.0;
    const topPad = 14.0;
    const bottomPad = 24.0;

    final chartW = (size.width - leftPad - rightPad).clamp(40.0, size.width);
    final chartH = (size.height - topPad - bottomPad).clamp(40.0, size.height);

    // Reference grid lines (values 2, 5, 8)
    for (final level in [2.0, 5.0, 8.0]) {
      final y = topPad + chartH * (1.0 - (level - 1.0) / 9.0);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartW, y),
        Paint()
          ..color = gridColor.withValues(alpha: 0.35)
          ..strokeWidth = 1,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: level.toInt().toString(),
          style: TextStyle(color: labelColor, fontSize: 9.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(4, y - tp.height / 2));
    }

    if (points.isEmpty) return;

    Offset pointAt(int idx, double value) {
      final x = points.length == 1
          ? leftPad + chartW / 2
          : leftPad + (idx / (points.length - 1)) * chartW;
      final y = topPad + chartH * (1.0 - ((value.clamp(1.0, 10.0) - 1.0) / 9.0));
      return Offset(x, y);
    }

    final stressOffsets = [
      for (var i = 0; i < points.length; i++) pointAt(i, points[i].avgStress),
    ];
    final overOffsets = [
      for (var i = 0; i < points.length; i++)
        pointAt(i, points[i].avgOverthinking),
    ];

    void drawSmoothSeries(List<Offset> pts, Color color, bool fillArea) {
      if (pts.length == 1) {
        canvas.drawCircle(pts.first, 5, Paint()..color = color);
        return;
      }
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 0; i < pts.length - 1; i++) {
        final midX = (pts[i].dx + pts[i + 1].dx) / 2;
        path.cubicTo(
          midX,
          pts[i].dy,
          midX,
          pts[i + 1].dy,
          pts[i + 1].dx,
          pts[i + 1].dy,
        );
      }

      if (fillArea) {
        final fill = Path.from(path)
          ..lineTo(pts.last.dx, topPad + chartH)
          ..lineTo(pts.first.dx, topPad + chartH)
          ..close();
        canvas.drawPath(
          fill,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, topPad),
              Offset(0, topPad + chartH),
              [color.withValues(alpha: 0.24), color.withValues(alpha: 0.0)],
            ),
        );
      }

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = color,
      );

      for (final p in pts) {
        canvas.drawCircle(p, 3.6, Paint()..color = color);
      }
    }

    drawSmoothSeries(overOffsets, overthinkingColor, false);
    drawSmoothSeries(stressOffsets, stressColor, true);

    // Date labels along bottom (show up to 5 evenly spaced labels cleanly)
    final step = points.length <= 5 ? 1 : (points.length / 4).ceil();
    for (var i = 0; i < points.length; i += step) {
      final pt = stressOffsets[i];
      final tp = TextPainter(
        text: TextSpan(
          text: points[i].label,
          style: TextStyle(color: labelColor, fontSize: 9.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((pt.dx - tp.width / 2).clamp(leftPad, size.width - tp.width), topPad + chartH + 6));
    }
  }

  @override
  bool shouldRepaint(covariant StressTrendChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.stressColor != stressColor ||
      oldDelegate.overthinkingColor != overthinkingColor;
}
