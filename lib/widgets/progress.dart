import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// A progress ring: a soft track, an emerald sweep and a gold cap.
///
/// It animates once from zero when it appears, and again whenever [value]
/// changes. Motion is the only flourish: no glow, no gradient bloom.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 74,
    this.stroke = 7,
    this.label,
    this.caption,
    this.color,
    this.track,
    this.cap,
  });

  /// 0..1.
  final double value;
  final double size;
  final double stroke;

  /// Big text in the middle, usually a percentage.
  final String? label;
  final String? caption;

  /// Overrides for a ring drawn on a gradient, where the default emerald and
  /// navy track would disappear.
  final Color? color;
  final Color? track;
  final Color? cap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0)),
        duration: AppMotion.slow,
        curve: AppMotion.curve,
        builder: (BuildContext context, double v, Widget? _) {
          return CustomPaint(
            painter: _RingPainter(
              value: v,
              track: t.surface,
              color: t.action,
              cap: t.accent,
              stroke: stroke,
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (label != null)
                    Text(
                      label!,
                      style: AppText.h2(t, size: size * 0.24).copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (caption != null)
                    Text(caption!, style: AppText.caption(t, size: 13)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.track,
    required this.color,
    required this.cap,
    required this.stroke,
  });

  final double value;
  final Color track;
  final Color color;
  final Color cap;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = (size.shortestSide - stroke) / 2;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);
    final Paint base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(center, radius, base);
    if (value <= 0) {
      return;
    }
    // Counter-clockwise from twelve, so the sweep grows the way the page is
    // read. The whole app is RTL, so the ring mirrors the LTR default.
    final double sweep = -6.28318530718 * value;
    final Paint arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -1.57079632679, sweep, false, arc);
    // A small gold cap at the head of the sweep, the sheet's detail.
    final Offset head = Offset(
      center.dx + radius * math.cos(-1.57079632679 + sweep),
      center.dy + radius * math.sin(-1.57079632679 + sweep),
    );
    canvas.drawCircle(
      head,
      stroke / 2,
      Paint()..color = cap,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

/// A progress bar: a rounded track and an emerald fill, animating to [value].
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.height = 7,
    this.color,
  });

  final double value;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return ClipRRect(
      borderRadius: AppRadius.pillAll,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0)),
        duration: AppMotion.slow,
        curve: AppMotion.curve,
        builder: (BuildContext context, double v, Widget? _) {
          // Pinned to RTL: the indicator fills from the start edge, and in this
          // layout that is always the right edge, whatever the row around it is
          // doing.
          return Directionality(
            textDirection: TextDirection.rtl,
            child: LinearProgressIndicator(
              value: v,
              minHeight: height,
              backgroundColor: t.surface,
              valueColor: AlwaysStoppedAnimation<Color>(color ?? t.action),
            ),
          );
        },
      ),
    );
  }
}
