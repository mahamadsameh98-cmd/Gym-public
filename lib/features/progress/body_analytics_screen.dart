import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/inbody.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The window of time the charts cover.
enum BodyRange {
  month1('شهر', Duration(days: 30)),
  months3('3 شهور', Duration(days: 91)),
  months6('6 شهور', Duration(days: 182)),
  year('سنة', Duration(days: 365)),
  all('الكل', null);

  const BodyRange(this.label, this.window);

  final String label;

  /// Null means every reading he has.
  final Duration? window;

  /// The first moment inside this window, counted back from [now].
  DateTime? start(DateTime now) =>
      window == null ? null : now.subtract(window!);
}

/// One number that was printed on an InBody sheet, and every time it was.
class BodyPoint {
  const BodyPoint(this.at, this.value);

  final DateTime at;
  final double value;
}

/// Every reading of one field, oldest first, inside the window.
///
/// The source is the confirmed readings only: a number a camera guessed and the
/// member did not accept is not a measurement, and a chart drawn from one would
/// be a chart of something that never happened.
List<BodyPoint> pointsFor(
  List<InBodyReading> readings,
  InBodyField field,
  BodyRange range,
  DateTime now,
) {
  final DateTime? from = range.start(now);
  final List<BodyPoint> points = <BodyPoint>[];
  for (final InBodyReading r in readings) {
    if (from != null && r.at.isBefore(from)) {
      continue;
    }
    final double? v = r.of(field);
    if (v == null) {
      continue;
    }
    points.add(BodyPoint(r.at, v));
  }
  points.sort((BodyPoint a, BodyPoint b) => a.at.compareTo(b.at));
  return points;
}

/// The change from the reading before, or null when there is nothing to
/// compare with. Positive means the number went up.
double? changeAt(List<BodyPoint> points, int index) {
  if (index <= 0 || index >= points.length) {
    return null;
  }
  return points[index].value - points[index - 1].value;
}

/// تحليل الجسم: الوزن والدهون والعضلات مع الوقت.
///
/// Everything on this screen comes from readings the member confirmed. There is
/// no estimate, no interpolated value and no "average" standing in for a
/// measurement that was never taken: a metric with nothing in the window says
/// so instead of drawing a flat line.
class BodyAnalyticsScreen extends StatefulWidget {
  const BodyAnalyticsScreen({
    super.key,
    required this.api,
    required this.memberId,
  });

  final ApiClient api;
  final String memberId;

  @override
  State<BodyAnalyticsScreen> createState() => _BodyAnalyticsScreenState();
}

class _BodyAnalyticsScreenState extends State<BodyAnalyticsScreen> {
  late final Future<List<InBodyReading>> _readings =
      widget.api.inBodyReadings(widget.memberId);
  BodyRange _range = BodyRange.months3;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<InBodyReading>>(
          future: _readings,
          builder: (BuildContext context,
              AsyncSnapshot<List<InBodyReading>> snap) {
            final List<InBodyReading>? rows = snap.data;
            return ListView(
              padding: const EdgeInsets.only(bottom: AppSpace.xxl),
              children: <Widget>[
                const ScreenHeader(
                  title: 'تحليل الجسم',
                  subtitle: 'الأرقام اللي على ورق الإن بودي، مش تقديرات',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: _rangeRow(t),
                ),
                const SizedBox(height: AppSpace.lg),
                if (rows == null)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: t.action,
                            ),
                          ),
                          const SizedBox(width: AppSpace.md),
                          Text('بنجيب قياساتك', style: AppText.meta(t)),
                        ],
                      ),
                    ),
                  )
                else if (rows.isEmpty)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('لسه مفيش قياس', style: AppText.title(t, size: 16)),
                          const SizedBox(height: 4),
                          Text(
                            'أول ما تقرا ورقة الإن بودي وتأكد الأرقام، '
                            'الوزن والدهون والعضلات هيظهروا هنا مع الفرق بين كل '
                            'قراية واللي قبلها.',
                            key: const Key('body-analytics-empty'),
                            style: AppText.meta(t, size: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...<Widget>[
                  for (final InBodyField field in <InBodyField>[
                    InBodyField.weight,
                    InBodyField.bodyFatPercent,
                    InBodyField.skeletalMuscle,
                  ])
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                      child: _metricCard(t, rows, field),
                    ),
                  // Said once at the foot rather than under every card: the
                  // readings are his own paper, and the screen has no opinion
                  // about which direction is good.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
                    child: Text(
                      'الفرق محسوب بين كل قراية والقراية اللي قبلها. '
                      'مفيش رقم هنا متوقع ولا متوسط.',
                      style: AppText.meta(t, size: 12),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _rangeRow(AppTokens t) {
    return Row(
      children: <Widget>[
        for (final BodyRange r in BodyRange.values)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: InkWell(
              key: Key('body-range-${r.name}'),
              borderRadius: AppRadius.pillAll,
              onTap: () => setState(() => _range = r),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: _range == r ? t.action : t.surface,
                  borderRadius: AppRadius.pillAll,
                  border: Border.all(
                      color: _range == r ? t.action : t.border),
                ),
                child: Text(
                  r.label,
                  style: AppText.label(t, size: 12).copyWith(
                    color: _range == r ? t.onAction : t.textMuted,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _metricCard(
    AppTokens t,
    List<InBodyReading> rows,
    InBodyField field,
  ) {
    final DateTime now = DateTime.now();
    final List<BodyPoint> points = pointsFor(rows, field, _range, now);
    final BodyPoint? latest = points.isEmpty ? null : points.last;
    final double? change = changeAt(points, points.length - 1);
    return SurfaceCard(
      key: Key('body-card-${field.name}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(field.label, style: AppText.label(t, size: 14)),
              ),
              if (latest != null)
                Text(
                  shortDate(latest.at),
                  style: AppText.meta(t, size: 12),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (latest == null)
            Text(
              'مفيش قياس للرقم ده في الفترة دي.',
              key: Key('body-none-${field.name}'),
              style: AppText.meta(t, size: 13),
            )
          else ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  _number(latest.value),
                  key: Key('body-latest-${field.name}'),
                  style: AppText.h1(t, size: 28),
                ),
                if (field.unit.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 4),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(field.unit, style: AppText.meta(t, size: 12)),
                  ),
                ],
                const Spacer(),
                if (change != null) _changeTag(t, field, change),
              ],
            ),
            if (points.length >= 2) ...<Widget>[
              const SizedBox(height: 10),
              SizedBox(
                height: 72,
                child: CustomPaint(
                  key: Key('body-chart-${field.name}'),
                  size: Size.infinite,
                  painter: _LinePainter(
                    points: points,
                    line: t.action,
                    fill: t.action.withValues(alpha: 0.12),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // The shape of a line means nothing without its range. One
              // sentence rather than three pieces in a row: a row of numbers
              // under a right-to-left chart can be read in either order, and
              // "lowest" and "highest" must not depend on which end you start.
              Text(
                'القراءات بين ${_number(_lowest(points))} و '
                '${_number(_highest(points))}، وعددها ${points.length}.',
                key: Key('body-range-${field.name}'),
                style: AppText.meta(t, size: 11),
              ),
            ] else ...<Widget>[
              const SizedBox(height: 6),
              Text(
                'محتاج قياسين على الأقل في الفترة دي عشان يترسم خط.',
                key: Key('body-one-${field.name}'),
                style: AppText.meta(t, size: 12),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _changeTag(AppTokens t, InBodyField field, double change) {
    final bool up = change > 0;
    final bool flat = change.abs() < 0.05;
    final String text = flat
        ? 'زي اللي قبله'
        : '${up ? 'زاد' : 'قل'} ${_number(change.abs())}'
            '${field.unit.isEmpty ? '' : ' ${field.unit}'}';
    return Row(
      children: <Widget>[
        Icon(
          flat
              ? Icons.remove
              : (up ? Icons.arrow_upward : Icons.arrow_downward),
          size: 14,
          color: t.textMuted,
        ),
        const SizedBox(width: 4),
        Text(
          text,
          key: Key('body-change-${field.name}'),
          style: AppText.meta(t, size: 12),
        ),
      ],
    );
  }
}

/// One decimal for a measurement, no trailing zero: a scale that prints 78.4
/// did not measure 78.40.
String _number(double v) {
  final String s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

double _lowest(List<BodyPoint> points) => points
    .map((BodyPoint p) => p.value)
    .reduce((double a, double b) => a < b ? a : b);

double _highest(List<BodyPoint> points) => points
    .map((BodyPoint p) => p.value)
    .reduce((double a, double b) => a > b ? a : b);

/// A line through the points, with the area under it washed in the same colour.
///
/// The x axis is the calendar, not the row: two readings a year apart and two a
/// week apart must not be drawn the same distance from each other, because that
/// is how a chart tells a story the measurements do not.
class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.points,
    required this.line,
    required this.fill,
  });

  final List<BodyPoint> points;
  final Color line;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) {
      return;
    }
    final double lo = _lowest(points);
    final double hi = _highest(points);
    // A flat line still needs a band to sit in, or it draws on the top edge.
    final double span = (hi - lo).abs() < 0.01 ? 1 : hi - lo;
    final DateTime first = points.first.at;
    final int totalMs = points.last.at.difference(first).inMilliseconds;
    Offset at(BodyPoint p) {
      final double fx = totalMs <= 0
          ? 0
          : p.at.difference(first).inMilliseconds / totalMs;
      return Offset(
        fx * size.width,
        size.height - ((p.value - lo) / span) * (size.height - 8) - 4,
      );
    }

    final Path path = Path()..moveTo(at(points.first).dx, at(points.first).dy);
    for (int i = 1; i < points.length; i++) {
      final Offset o = at(points[i]);
      path.lineTo(o.dx, o.dy);
    }
    final Path area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(at(points.last), 3.5, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.points != points || old.line != line || old.fill != fill;
}

/// The line under the hub's own card: the latest of each number, in one
/// sentence, so the hub can show progress without drawing a chart on it.
String bodySummaryLine(List<InBodyReading> rows) {
  if (rows.isEmpty) {
    return 'لسه مفيش قياس. أول قراية هتظهر هنا.';
  }
  // The newest by its own date, whatever order the caller handed them in.
  InBodyReading latest = rows.first;
  for (final InBodyReading r in rows) {
    if (r.at.isAfter(latest.at)) {
      latest = r;
    }
  }
  final List<String> parts = <String>[];
  for (final InBodyField field in <InBodyField>[
    InBodyField.weight,
    InBodyField.bodyFatPercent,
    InBodyField.skeletalMuscle,
  ]) {
    final double? v = latest.of(field);
    if (v != null) {
      parts.add('${field.label} ${_number(v)}${field.unit.isEmpty ? '' : ' ${field.unit}'}');
    }
  }
  if (parts.isEmpty) {
    return 'آخر قراية ${shortDate(latest.at)}.';
  }
  return parts.join(' · ');
}

/// The icon a body metric wears on the hub.
GymIconData bodyIcon(InBodyField field) {
  switch (field) {
    case InBodyField.bodyFatPercent:
      return GymIcons.flame;
    case InBodyField.skeletalMuscle:
      return GymIcons.dumbbell;
    default:
      return GymIcons.flask;
  }
}
