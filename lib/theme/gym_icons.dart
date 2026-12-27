import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The GymReach icon set.
///
/// One family, drawn on a 24 x 24 grid with a thin line (1.7 at 24px), round
/// caps and round joins, and a matching solid variant for the one place the
/// identity fills a glyph: the selected item in the bottom bar. It replaces the
/// Material glyphs wherever an icon carries the identity, so the app stops
/// looking like a stock Material app.
///
/// Nothing here is a font: the shapes are path data, so there is no icon font
/// binary in the repo and no glyph to go missing on a device.
@immutable
class GymIconData {
  const GymIconData(
    this.name,
    this.path, {
    this.solid,
    this.directional = false,
  });

  final String name;

  /// Stroked outline, SVG path syntax on a 24 x 24 grid.
  final String path;

  /// Filled silhouette, used when the icon is active. Falls back to [path].
  final String? solid;

  /// True for glyphs that point along the text direction (arrows, chevrons):
  /// drawn for RTL, mirrored automatically in LTR.
  final bool directional;
}

/// Every glyph the app uses, named by what it means rather than what it draws.
class GymIcons {
  const GymIcons._();

  static const GymIconData home = GymIconData(
    'home',
    'M4 11.2 L12 4.4 L20 11.2 V19.2 C20 19.9 19.4 20.4 18.8 20.4 H15.2 V14.6 '
        'H8.8 V20.4 H5.2 C4.6 20.4 4 19.9 4 19.2 Z',
    solid: 'M12 3.4 L20.9 11.1 C21.2 11.4 21.2 11.8 21 12.1 C20.8 12.4 20.4 '
        '12.4 20.1 12.2 L20 12.1 V19.3 C20 20.2 19.3 20.9 18.4 20.9 H15.2 V15.2 '
        'H8.8 V20.9 H5.6 C4.7 20.9 4 20.2 4 19.3 V12.1 L3.9 12.2 C3.6 12.4 3.2 '
        '12.4 3 12.1 C2.8 11.8 2.8 11.4 3.1 11.1 Z',
  );

  static const GymIconData card = GymIconData(
    'card',
    'M3.2 7.6 C3.2 6.7 3.9 6 4.8 6 H19.2 C20.1 6 20.8 6.7 20.8 7.6 V16.4 '
        'C20.8 17.3 20.1 18 19.2 18 H4.8 C3.9 18 3.2 17.3 3.2 16.4 Z '
        'M3.2 10.4 H20.8 M6.6 14.4 H10.6',
    solid: 'M3 7.6 C3 6.5 3.9 5.6 5 5.6 H19 C20.1 5.6 21 6.5 21 7.6 V9.2 H3 Z '
        'M3 10.6 H21 V16.4 C21 17.5 20.1 18.4 19 18.4 H5 C3.9 18.4 3 17.5 3 '
        '16.4 Z',
  );

  static const GymIconData ticket = GymIconData(
    'ticket',
    'M4 8.6 C4 7.8 4.6 7.2 5.4 7.2 H18.6 C19.4 7.2 20 7.8 20 8.6 V10.3 '
        'C19.1 10.6 18.5 11.4 18.5 12.3 C18.5 13.2 19.1 14 20 14.3 V16 '
        'C20 16.8 19.4 17.4 18.6 17.4 H5.4 C4.6 17.4 4 16.8 4 16 V14.3 '
        'C4.9 14 5.5 13.2 5.5 12.3 C5.5 11.4 4.9 10.6 4 10.3 Z '
        'M12 8.8 V10.6 M12 12 V13.6 M12 15 V16.4',
    solid: 'M4 8.6 C4 7.8 4.6 7.2 5.4 7.2 H18.6 C19.4 7.2 20 7.8 20 8.6 V10.3 '
        'C19.1 10.6 18.5 11.4 18.5 12.3 C18.5 13.2 19.1 14 20 14.3 V16 '
        'C20 16.8 19.4 17.4 18.6 17.4 H5.4 C4.6 17.4 4 16.8 4 16 V14.3 '
        'C4.9 14 5.5 13.2 5.5 12.3 C5.5 11.4 4.9 10.6 4 10.3 Z',
  );

  static const GymIconData person = GymIconData(
    'person',
    'M12 11.5 C13.9 11.5 15.4 10 15.4 8.1 C15.4 6.2 13.9 4.7 12 4.7 '
        'C10.1 4.7 8.6 6.2 8.6 8.1 C8.6 10 10.1 11.5 12 11.5 Z '
        'M4.9 19.8 C4.9 16.6 8.1 14.3 12 14.3 C15.9 14.3 19.1 16.6 19.1 19.8',
    solid: 'M12 11.9 C14.2 11.9 16 10.1 16 7.9 C16 5.7 14.2 3.9 12 3.9 '
        'C9.8 3.9 8 5.7 8 7.9 C8 10.1 9.8 11.9 12 11.9 Z '
        'M12 13.6 C7.8 13.6 4.3 16.2 4.3 19.9 C4.3 20.3 4.6 20.6 5 20.6 '
        'H19 C19.4 20.6 19.7 20.3 19.7 19.9 C19.7 16.2 16.2 13.6 12 13.6 Z',
  );

  static const GymIconData search = GymIconData(
    'search',
    'M11 17.6 C14.65 17.6 17.6 14.65 17.6 11 C17.6 7.35 14.65 4.4 11 4.4 '
        'C7.35 4.4 4.4 7.35 4.4 11 C4.4 14.65 7.35 17.6 11 17.6 Z '
        'M16.2 16.2 L20 20',
  );

  static const GymIconData filter = GymIconData(
    'filter',
    'M4 9 H8.4 M12.8 9 H20 M4 16 H13.4 M17.8 16 H20 '
        'M10.6 6.8 C11.8 6.8 12.8 7.8 12.8 9 C12.8 10.2 11.8 11.2 10.6 11.2 '
        'C9.4 11.2 8.4 10.2 8.4 9 C8.4 7.8 9.4 6.8 10.6 6.8 Z '
        'M15.6 13.8 C16.8 13.8 17.8 14.8 17.8 16 C17.8 17.2 16.8 18.2 15.6 '
        '18.2 C14.4 18.2 13.4 17.2 13.4 16 C13.4 14.8 14.4 13.8 15.6 13.8 Z',
  );

  static const GymIconData flame = GymIconData(
    'flame',
    'M12 3.2 C12.8 6.2 15.4 7.4 16.4 9.8 C17.4 12.2 16.6 15.2 14.4 16.7 '
        'C13.7 17.2 12.9 17.4 12 17.4 C9.4 17.4 7.2 15.4 7.2 12.6 '
        'C7.2 11.2 7.7 10 8.6 8.8 C8.9 9.9 9.5 10.7 10.4 11.1 '
        'C10 8.6 10.6 5.6 12 3.2 Z',
  );

  static const GymIconData clock = GymIconData(
    'clock',
    'M12 3.6 C16.64 3.6 20.4 7.36 20.4 12 C20.4 16.64 16.64 20.4 12 20.4 '
        'C7.36 20.4 3.6 16.64 3.6 12 C3.6 7.36 7.36 3.6 12 3.6 Z '
        'M12 7.6 V12.3 L15.3 14.1',
  );

  static const GymIconData heart = GymIconData(
    'heart',
    'M12 20.2 C11.6 19.8 4.4 15.4 4.4 10.6 C4.4 7.9 6.4 6 8.9 6 '
        'C10.4 6 11.5 6.8 12 7.6 C12.5 6.8 13.6 6 15.1 6 C17.6 6 19.6 7.9 '
        '19.6 10.6 C19.6 15.4 12.4 19.8 12 20.2 Z',
    solid: 'M12 20.9 C11.7 20.6 3.6 15.7 3.6 10.4 C3.6 7.4 5.9 5.2 8.7 5.2 '
        'C10.3 5.2 11.5 5.9 12 6.7 C12.5 5.9 13.7 5.2 15.3 5.2 C18.1 5.2 '
        '20.4 7.4 20.4 10.4 C20.4 15.7 12.3 20.6 12 20.9 Z',
  );

  static const GymIconData settings = GymIconData(
    'settings',
    'M12.00 1.60 L15.06 2.06 L15.21 4.24 L17.94 6.06 L19.35 4.65 L21.19 7.13 L19.76 8.79 L20.40 12.00 L22.40 12.00 L21.94 15.06 L19.76 15.21 L17.94 17.94 L19.35 19.35 L16.87 21.19 L15.21 19.76 L12.00 20.40 L12.00 22.40 L8.94 21.94 L8.79 19.76 L6.06 17.94 L4.65 19.35 L2.81 16.87 L4.24 15.21 L3.60 12.00 L1.60 12.00 L2.06 8.94 L4.24 8.79 L6.06 6.06 L4.65 4.65 L7.13 2.81 L8.79 4.24 L12.00 3.60 Z  '
        'M12 8.6 C13.88 8.6 15.4 10.12 15.4 12 C15.4 13.88 13.88 15.4 12 15.4 '
        'C10.12 15.4 8.6 13.88 8.6 12 C8.6 10.12 10.12 8.6 12 8.6 Z',
  );

  /// A speech bubble: the messages door. Drawn to the family's grid and
  /// stroke, with a solid version so the selected tab fills like the rest.
  static const GymIconData message = GymIconData(
    'message',
    'M3.4 8 C3.4 6.9 4.3 6 5.4 6 H18.6 C19.7 6 20.6 6.9 20.6 8 V15 '
        'C20.6 16.1 19.7 17 18.6 17 H10.4 L6.4 20 V17 H5.4 '
        'C4.3 17 3.4 16.1 3.4 15 Z '
        'M7.4 10.2 H16.6 M7.4 13 H13.4',
    solid: 'M3.4 8 C3.4 6.9 4.3 6 5.4 6 H18.6 C19.7 6 20.6 6.9 20.6 8 V15 '
        'C20.6 16.1 19.7 17 18.6 17 H10.4 L6.4 20 V17 H5.4 '
        'C4.3 17 3.4 16.1 3.4 15 Z',
  );

  static const GymIconData bell = GymIconData(
    'bell',
    'M6.4 16.6 H17.6 L16.2 14.4 V11 C16.2 8.7 14.3 6.8 12 6.8 '
        'C9.7 6.8 7.8 8.7 7.8 11 V14.4 Z '
        'M10.2 19.2 C10.6 20 11.2 20.4 12 20.4 C12.8 20.4 13.4 20 13.8 19.2 '
        'M12 6.8 V4.8',
  );

  static const GymIconData dumbbell = GymIconData(
    'dumbbell',
    'M4.6 9.4 V14.6 M8 7 V17 M16 7 V17 M19.4 9.4 V14.6 M8 12 H16',
  );

  static const GymIconData star = GymIconData(
    'star',
    'M12 3.8 L14.5 9.3 L20.3 9.9 L15.9 13.9 L17.1 19.6 L12 16.6 L6.9 19.6 '
        'L8.1 13.9 L3.7 9.9 L9.5 9.3 Z',
    solid: 'M12 3.2 L14.7 9.1 L21 9.8 L16.4 14.1 L17.7 20.3 L12 17.1 L6.3 '
        '20.3 L7.6 14.1 L3 9.8 L9.3 9.1 Z',
  );

  static const GymIconData pin = GymIconData(
    'pin',
    'M12 20.6 C12 20.6 18.4 14.4 18.4 10.4 C18.4 6.9 15.5 4 12 4 '
        'C8.5 4 5.6 6.9 5.6 10.4 C5.6 14.4 12 20.6 12 20.6 Z '
        'M12 12.5 C13.4 12.5 14.5 11.4 14.5 10 C14.5 8.6 13.4 7.5 12 7.5 '
        'C10.6 7.5 9.5 8.6 9.5 10 C9.5 11.4 10.6 12.5 12 12.5 Z',
  );

  static const GymIconData navigate = GymIconData(
    'navigate',
    'M20 4 L4.4 10.8 L11 12.8 L13 19.4 Z',
  );

  static const GymIconData arrow = GymIconData(
    'arrow',
    'M19 12 H5.4 M11.2 5.8 L4.8 12 L11.2 18.2',
    directional: true,
  );

  static const GymIconData chevron = GymIconData(
    'chevron',
    'M15 5.4 L8.4 12 L15 18.6',
    directional: true,
  );

  static const GymIconData check = GymIconData(
    'check',
    'M4.8 12.6 L9.4 17.2 L19.2 6.8',
  );

  static const GymIconData info = GymIconData(
    'info',
    'M12 3.6 C16.64 3.6 20.4 7.36 20.4 12 C20.4 16.64 16.64 20.4 12 20.4 '
        'C7.36 20.4 3.6 16.64 3.6 12 C3.6 7.36 7.36 3.6 12 3.6 Z '
        'M12 11 V16.4 '
        'M12 7.2 C12.5 7.2 12.9 7.6 12.9 8.1 C12.9 8.6 12.5 9 12 9 '
        'C11.5 9 11.1 8.6 11.1 8.1 C11.1 7.6 11.5 7.2 12 7.2 Z',
  );

  static const GymIconData lock = GymIconData(
    'lock',
    'M7.8 10.4 V8.2 C7.8 5.9 9.7 4 12 4 C14.3 4 16.2 5.9 16.2 8.2 V10.4 '
        'M5.9 10.4 H18.1 C18.6 10.4 19 10.8 19 11.3 V18.5 C19 19 18.6 19.4 '
        '18.1 19.4 H5.9 C5.4 19.4 5 19 5 18.5 V11.3 C5 10.8 5.4 10.4 5.9 10.4 Z',
  );

  static const GymIconData qr = GymIconData(
    'qr',
    'M4.6 4.6 H9.4 V9.4 H4.6 Z M14.6 4.6 H19.4 V9.4 H14.6 Z '
        'M4.6 14.6 H9.4 V19.4 H4.6 Z M14.6 14.6 H16.4 V16.4 H14.6 Z '
        'M17.6 17.6 H19.4 V19.4 H17.6 Z M14.6 19.4 H16.4 M19.4 14.6 V16.4',
  );

  static const GymIconData calendar = GymIconData(
    'calendar',
    'M4.4 8.6 C4.4 7.7 5.1 7 6 7 H18 C18.9 7 19.6 7.7 19.6 8.6 V18 '
        'C19.6 18.9 18.9 19.6 18 19.6 H6 C5.1 19.6 4.4 18.9 4.4 18 Z '
        'M4.4 11.4 H19.6 M8.4 4.6 V8.8 M15.6 4.6 V8.8',
  );

  static const GymIconData chart = GymIconData(
    'chart',
    'M5 19.4 V13.6 M12 19.4 V6.8 M19 19.4 V10.4 M3.6 19.4 H20.4',
  );

  static const GymIconData nutrition = GymIconData(
    'nutrition',
    'M12 20 C8.6 20 6.4 17.2 6.4 13.6 C6.4 10.6 8.8 8.6 12 8.6 '
        'C15.2 8.6 17.6 10.6 17.6 13.6 C17.6 17.2 15.4 20 12 20 Z '
        'M12 8.6 C12 6.6 12.7 5.2 14.3 4.4',
  );

  static const GymIconData capsule = GymIconData(
    'capsule',
    'M8.8 3.6 H15.2 C16 3.6 16.6 4.2 16.6 5 V19 C16.6 19.8 16 20.4 15.2 '
        '20.4 H8.8 C8 20.4 7.4 19.8 7.4 19 V5 C7.4 4.2 8 3.6 8.8 3.6 Z '
        'M7.4 11.6 H16.6',
  );

  static const GymIconData flask = GymIconData(
    'flask',
    'M9.6 4 H14.4 M10.6 4 V9.4 L6.4 17.4 C6 18.4 6.8 19.6 8 19.6 H16 '
        'C17.2 19.6 18 18.4 17.6 17.4 L13.4 9.4 V4 M8.2 14.6 H15.8',
  );

  static const GymIconData steps = GymIconData(
    'steps',
    'M12.6 4.6 C14 4.6 15 5.8 15 7.3 C15 8.8 14 10 12.6 10 '
        'C11.2 10 10.2 8.8 10.2 7.3 C10.2 5.8 11.2 4.6 12.6 4.6 Z '
        'M12.6 12.4 C14.2 12.4 15.4 13.3 15.4 14.4 C15.4 15.5 14.2 16.4 12.6 '
        '16.4 C11 16.4 9.8 15.5 9.8 14.4 C9.8 13.3 11 12.4 12.6 12.4 Z',
  );

  static const GymIconData radio = GymIconData(
    'radio',
    'M12 4.4 C16.2 4.4 19.6 7.8 19.6 12 C19.6 16.2 16.2 19.6 12 19.6 '
        'C7.8 19.6 4.4 16.2 4.4 12 C4.4 7.8 7.8 4.4 12 4.4 Z',
  );

  static const GymIconData radioOn = GymIconData(
    'radioOn',
    'M12 4.4 C16.2 4.4 19.6 7.8 19.6 12 C19.6 16.2 16.2 19.6 12 19.6 '
        'C7.8 19.6 4.4 16.2 4.4 12 C4.4 7.8 7.8 4.4 12 4.4 Z',
    solid: 'M12 7 C14.8 7 17 9.2 17 12 C17 14.8 14.8 17 12 17 '
        'C9.2 17 7 14.8 7 12 C7 9.2 9.2 7 12 7 Z',
  );

  static const GymIconData addPhoto = GymIconData(
    'addPhoto',
    'M4 8.6 C4 7.7 4.7 7 5.6 7 H8.2 L9.6 5 H14.4 L15.8 7 H18.4 '
        'C19.3 7 20 7.7 20 8.6 V17.4 C20 18.3 19.3 19 18.4 19 H5.6 '
        'C4.7 19 4 18.3 4 17.4 Z '
        'M12 16.4 C13.8 16.4 15.2 15 15.2 13.2 C15.2 11.4 13.8 10 12 10 '
        'C10.2 10 8.8 11.4 8.8 13.2 C8.8 15 10.2 16.4 12 16.4 Z',
  );

  /// The pencil beside a thing the owner can change. Small by design: it marks
  /// what is editable without competing with what is written.
  static const GymIconData edit = GymIconData(
    'edit',
    'M4.2 19.8 L4.9 16.2 L15.9 5.2 C16.7 4.4 18 4.4 18.8 5.2 L18.9 5.3 '
        'C19.7 6.1 19.7 7.4 18.9 8.2 L7.9 19.2 Z '
        'M14.4 6.7 L17.4 9.7',
  );
}

/// Draws one glyph from [GymIcons].
///
/// [filled] paints the solid silhouette instead of the outline, which is how
/// the bottom bar marks the selected tab. [flip] mirrors the glyph; glyphs
/// marked directional already follow the text direction, so an arrow points
/// forward in Arabic and English without a second path.
class GymIcon extends StatelessWidget {
  const GymIcon(
    this.data, {
    super.key,
    this.size = 22,
    this.color,
    this.filled = false,
    this.flip = false,
    this.strokeWidth,
  });

  final GymIconData data;
  final double size;
  final Color? color;
  final bool filled;
  final bool flip;

  /// Stroke in 24-grid units. Defaults to 1.7, the family's thin line.
  final double? strokeWidth;

  @override
  Widget build(BuildContext context) {
    final Color resolved = color ??
        IconTheme.of(context).color ??
        DefaultTextStyle.of(context).style.color ??
        const Color(0xFFFFFFFF);
    final bool mirror = flip ||
        (data.directional && Directionality.of(context) == TextDirection.ltr);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GymIconPainter(
          source: filled ? (data.solid ?? data.path) : data.path,
          color: resolved,
          stroke: strokeWidth ?? 1.7,
          filled: filled,
          mirror: mirror,
        ),
        isComplex: false,
      ),
    );
  }
}

class _GymIconPainter extends CustomPainter {
  _GymIconPainter({
    required this.source,
    required this.color,
    required this.stroke,
    required this.filled,
    required this.mirror,
  });

  final String source;
  final Color color;
  final double stroke;
  final bool filled;
  final bool mirror;

  static final Map<String, ui.Path> _cache = <String, ui.Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.shortestSide / 24.0;
    final ui.Path path = _cache.putIfAbsent(source, () => _parse(source));
    canvas.save();
    canvas.scale(scale);
    if (mirror) {
      canvas.translate(24, 0);
      canvas.scale(-1, 1);
    }
    final Paint paint = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke;
    if (!filled) {
      paint
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
    }
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GymIconPainter old) =>
      old.source != source ||
      old.color != color ||
      old.stroke != stroke ||
      old.filled != filled ||
      old.mirror != mirror;

  /// A small SVG path reader: M L H V C Q Z, absolute or relative. That is the
  /// whole command set the glyphs above use, so there is no dependency and no
  /// font involved.
  static ui.Path _parse(String d) {
    final ui.Path path = ui.Path();
    final RegExp token = RegExp(r'([MLHVCQZmlhvcqz])([^MLHVCQZmlhvcqz]*)');
    double x = 0;
    double y = 0;
    double startX = 0;
    double startY = 0;
    for (final RegExpMatch m in token.allMatches(d)) {
      final String cmd = m.group(1)!;
      final List<double> a = m
          .group(2)!
          .trim()
          .split(RegExp(r'[\s,]+'))
          .where((String s) => s.isNotEmpty)
          .map(double.parse)
          .toList();
      final bool rel = cmd == cmd.toLowerCase();
      final String c = cmd.toUpperCase();
      switch (c) {
        case 'M':
          for (int i = 0; i + 1 < a.length; i += 2) {
            final double nx = rel ? x + a[i] : a[i];
            final double ny = rel ? y + a[i + 1] : a[i + 1];
            if (i == 0) {
              path.moveTo(nx, ny);
              startX = nx;
              startY = ny;
            } else {
              path.lineTo(nx, ny);
            }
            x = nx;
            y = ny;
          }
        case 'L':
          for (int i = 0; i + 1 < a.length; i += 2) {
            final double nx = rel ? x + a[i] : a[i];
            final double ny = rel ? y + a[i + 1] : a[i + 1];
            path.lineTo(nx, ny);
            x = nx;
            y = ny;
          }
        case 'H':
          for (final double v in a) {
            final double nx = rel ? x + v : v;
            path.lineTo(nx, y);
            x = nx;
          }
        case 'V':
          for (final double v in a) {
            final double ny = rel ? y + v : v;
            path.lineTo(x, ny);
            y = ny;
          }
        case 'C':
          for (int i = 0; i + 5 < a.length; i += 6) {
            final double c1x = rel ? x + a[i] : a[i];
            final double c1y = rel ? y + a[i + 1] : a[i + 1];
            final double c2x = rel ? x + a[i + 2] : a[i + 2];
            final double c2y = rel ? y + a[i + 3] : a[i + 3];
            final double nx = rel ? x + a[i + 4] : a[i + 4];
            final double ny = rel ? y + a[i + 5] : a[i + 5];
            path.cubicTo(c1x, c1y, c2x, c2y, nx, ny);
            x = nx;
            y = ny;
          }
        case 'Q':
          for (int i = 0; i + 3 < a.length; i += 4) {
            final double cx = rel ? x + a[i] : a[i];
            final double cy = rel ? y + a[i + 1] : a[i + 1];
            final double nx = rel ? x + a[i + 2] : a[i + 2];
            final double ny = rel ? y + a[i + 3] : a[i + 3];
            path.quadraticBezierTo(cx, cy, nx, ny);
            x = nx;
            y = ny;
          }
        case 'Z':
          path.close();
          x = startX;
          y = startY;
      }
    }
    return path;
  }
}
