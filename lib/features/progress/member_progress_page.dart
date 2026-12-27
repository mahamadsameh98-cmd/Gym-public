import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/surface_card.dart';
import 'goal_progress.dart';

/// The member's own progress page: his photo with a ring, what he measures
/// now against his goal, the line of his readings over time, and the goal
/// itself.
///
/// The ring is the only thing here that can lie, so it is built from
/// [GoalProgress] and never from arithmetic done in the widget. One reading
/// shows «محتاج قياسين» instead of a percentage; a move the wrong way shows 0
/// percent and says how far; a target equal to the start asks for a goal.
class MemberProgressPage extends StatefulWidget {
  const MemberProgressPage({
    super.key,
    required this.name,
    required this.metricLabel,
    required this.unit,
    required this.readings,
    required this.dates,
    required this.target,
    required this.higherIsBetter,
    this.initial = 'م',
  });

  final String name;
  final String metricLabel;
  final String unit;

  /// Every measurement of this metric, oldest first.
  final List<double> readings;
  final List<DateTime> dates;
  final double? target;
  final bool higherIsBetter;
  final String initial;

  @override
  State<MemberProgressPage> createState() => _MemberProgressPageState();
}

/// How the chart's horizontal axis is bucketed.
enum ChartScale { daily, weekly, monthly }

class _MemberProgressPageState extends State<MemberProgressPage> {
  ChartScale? _scale;

  /// The scale the data itself suggests: a member with four readings over two
  /// months opens on monthly rather than on a mostly empty daily axis.
  ChartScale get _defaultScale {
    if (widget.dates.length < 2) {
      return ChartScale.daily;
    }
    final int days =
        widget.dates.last.difference(widget.dates.first).inDays.abs();
    if (days <= 21) {
      return ChartScale.daily;
    }
    if (days <= 120) {
      return ChartScale.weekly;
    }
    return ChartScale.monthly;
  }

  ChartScale get _shown => _scale ?? _defaultScale;

  /// One point per bucket, the last reading in each: the line is what he
  /// measured, not an average the app invented.
  List<({DateTime at, double value})> _points() {
    final List<({DateTime at, double value})> rows =
        <({DateTime at, double value})>[
      for (int i = 0; i < widget.readings.length; i++)
        (at: widget.dates[i], value: widget.readings[i]),
    ];
    if (_shown == ChartScale.daily) {
      return rows;
    }
    final Map<String, ({DateTime at, double value})> buckets =
        <String, ({DateTime at, double value})>{};
    for (final ({DateTime at, double value}) row in rows) {
      final String key = _shown == ChartScale.weekly
          ? '${row.at.year}-${_weekOfYear(row.at)}'
          : '${row.at.year}-${row.at.month}';
      buckets[key] = row;
    }
    return buckets.values.toList()
      ..sort((({DateTime at, double value}) a,
              ({DateTime at, double value}) b) =>
          a.at.compareTo(b.at));
  }

  static int _weekOfYear(DateTime d) =>
      ((d.difference(DateTime(d.year)).inDays) / 7).floor();

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<double> readings = widget.readings;
    final List<DateTime> dates = widget.dates;
    final GoalProgress p = GoalProgress.of(
      readings: readings,
      target: widget.target,
      higherIsBetter: widget.higherIsBetter,
    );

    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.xxl),
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: t.tint,
                    border: Border.all(color: t.border),
                  ),
                  child: Text(widget.initial, style: AppText.h1(t, size: 24)),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(widget.name, style: AppText.h1(t, size: 20)),
                      const SizedBox(height: 2),
                      Text('هدفك: ${widget.metricLabel}',
                          style: AppText.caption(t, size: 13)),
                    ],
                  ),
                ),
                _Ring(progress: p, unit: widget.unit),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            _Numbers(progress: p, metricLabel: widget.metricLabel, unit: widget.unit),
            const SizedBox(height: AppSpace.lg),
            if (_points().length >= 2)
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text('قياساتك مع الوقت',
                            style: AppText.label(t, size: 14)),
                        const Spacer(),
                        // The scale belongs to the chart, where it changes
                        // what he is looking at.
                        for (final ChartScale scale in ChartScale.values)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 4),
                            child: GestureDetector(
                              key: Key('chart-scale-${scale.name}'),
                              onTap: () => setState(() => _scale = scale),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _shown == scale ? t.action : t.tint,
                                  borderRadius: AppRadius.pillAll,
                                ),
                                child: Text(
                                  switch (scale) {
                                    ChartScale.daily => 'يومي',
                                    ChartScale.weekly => 'أسبوعي',
                                    ChartScale.monthly => 'شهري',
                                  },
                                  style: AppText.meta(t, size: 11).copyWith(
                                    color: _shown == scale
                                        ? t.background
                                        : t.textMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 130,
                      child: CustomPaint(
                        painter: _LinePainter(
                          points: _points(),
                          color: t.action,
                          grid: t.border,
                          labelColor: t.textMuted,
                          unit: widget.unit,
                          direction: Directionality.of(context),
                          scale: _shown,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpace.md),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('الهدف', style: AppText.label(t, size: 14)),
                  const SizedBox(height: 6),
                  Text(
                    widget.target == null
                        ? 'لسه مفيش هدف محدد. حدد هدفك عشان نشوف تقدمك.'
                        : '${widget.metricLabel} يوصل ${_num(widget.target!)} '
                            '${widget.unit}',
                    style: AppText.body(t, size: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

/// The percentage ring, or the sentence that replaces it.
class _Ring extends StatelessWidget {
  const _Ring({required this.progress, required this.unit});

  final GoalProgress progress;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final bool hasPercent = progress.state == GoalState.progress ||
        progress.state == GoalState.reached ||
        progress.state == GoalState.behindStart;
    return SizedBox(
      width: 72,
      height: 72,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          SizedBox(
            width: 72,
            height: 72,
            child: CircularProgressIndicator(
              value: hasPercent ? progress.percent / 100 : 0,
              strokeWidth: 6,
              backgroundColor: t.tint,
              valueColor: AlwaysStoppedAnimation<Color>(t.action),
            ),
          ),
          if (hasPercent)
            Text(
              '${progress.percent}%',
              key: const Key('goal-percent'),
              style: AppText.h1(t, size: 16),
            )
          // «محتاج قياسين» is the answer to a missing reading, not to a missing
          // goal. A page with no goal says so under the numbers; the ring stays
          // empty rather than borrowing the wrong sentence.
          else if (progress.state == GoalState.needsTwoReadings)
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                'محتاج\nقياسين',
                key: const Key('goal-needs-two'),
                textAlign: TextAlign.center,
                style: AppText.meta(t, size: 10),
              ),
            ),
        ],
      ),
    );
  }
}

/// Current, goal, and what is left.
class _Numbers extends StatelessWidget {
  const _Numbers(
      {required this.progress, required this.metricLabel, required this.unit});

  final GoalProgress progress;
  final String metricLabel;
  final String unit;

  /// Whether the last reading moved away from the target.
  static bool _wentBackwards(GoalProgress p) {
    final double? moved = p.moved;
    final double? start = p.start;
    final double? target = p.target;
    if (moved == null || start == null || target == null) {
      return false;
    }
    // Toward the target is the same sign as (target - start).
    return moved.sign != (target - start).sign && moved != 0;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    String n(double? v) => v == null
        ? '—'
        : (v == v.roundToDouble()
            ? v.toStringAsFixed(0)
            : v.toStringAsFixed(1));
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              _Cell(label: 'دلوقتي', value: '${n(progress.latest)} $unit'),
              _Cell(label: 'الهدف', value: '${n(progress.target)} $unit'),
              _Cell(label: 'فاضل', value: '${n(progress.remaining)} $unit'),
            ],
          ),
          if (progress.start != null && progress.state != GoalState.noGoal)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'بدأت من ${n(progress.start)} $unit.',
                key: const Key('goal-start-line'),
                style: AppText.meta(t, size: 12),
              ),
            ),
          // The change and the percentage are said together, so the two can
          // never disagree: a ring at 51 with a line that says 0 is the fault.
          if (progress.state == GoalState.behindStart) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'إنت ورا نقطة البداية بـ${n(progress.awayBy)} $unit، فالنسبة '
              'واقفة على 0% لحد ما ترجع لنقطة البداية.',
              key: const Key('goal-wrong-way'),
              style: AppText.meta(t, size: 12).copyWith(color: t.accent),
            ),
          ] else if (progress.state == GoalState.progress &&
              progress.moved != null &&
              _wentBackwards(progress)) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'إنت عند ${progress.percent}%، واتحركت ${n(progress.moved!.abs())} '
              '$unit في الاتجاه الغلط من آخر قياس.',
              key: const Key('goal-slipped'),
              style: AppText.meta(t, size: 12).copyWith(color: t.accent),
            ),
          ] else if (progress.state == GoalState.reached) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'وصلت لهدفك. النسبة 100% والسكة اللي بعدها الحفاظ عليه.',
              key: const Key('goal-reached'),
              style: AppText.meta(t, size: 12).copyWith(color: t.action),
            ),
          ],
          if (progress.state == GoalState.needsTwoReadings) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'محتاج قياسين على الأقل عشان نحسب نسبة. القياس اللي عندك محفوظ.',
              key: const Key('goal-one-reading'),
              style: AppText.meta(t, size: 12),
            ),
          ],
          if (progress.state == GoalState.noGoal) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'مفيش هدف متسجل، فمفيش نسبة تتحسب.',
              key: const Key('goal-none'),
              style: AppText.meta(t, size: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppText.meta(t, size: 12)),
        const SizedBox(height: 2),
        Text(value, style: AppText.label(t, size: 14)),
      ],
    );
  }
}

/// The readings as a line, drawn from the data and nothing else.
///
/// The plot is padded above and below the readings, so the line never rides on
/// the frame: a line touching the edge reads as a chart that was cut off. The
/// axis carries dates, and its spacing follows the scale the member picked.
class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.points,
    required this.color,
    required this.grid,
    required this.labelColor,
    required this.unit,
    required this.direction,
    required this.scale,
  });

  final List<({DateTime at, double value})> points;
  final Color color;
  final Color grid;
  final Color labelColor;
  final String unit;
  final TextDirection direction;
  final ChartScale scale;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) {
      return;
    }
    final List<double> values = <double>[
      for (final ({DateTime at, double value}) p in points) p.value
    ];
    double low = values.reduce((double a, double b) => a < b ? a : b);
    double high = values.reduce((double a, double b) => a > b ? a : b);
    // Room above and below, a tenth of the range or half a unit, whichever is
    // more: the line stays inside the frame instead of touching it.
    final double pad = ((high - low) * 0.18).clamp(0.5, 50);
    low -= pad;
    high += pad;
    if ((high - low).abs() < 0.01) {
      high = low + 1;
    }

    final Paint line = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final Paint dot = Paint()..color = color;
    final Paint rule = Paint()
      ..color = grid
      ..strokeWidth = 1;

    const double bottomPad = 18;
    final double plotHeight = size.height - bottomPad;
    for (int i = 1; i < 4; i++) {
      final double y = plotHeight * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
    }

    final Path path = Path();
    for (int i = 0; i < points.length; i++) {
      final double x = size.width * i / (points.length - 1);
      final double y =
          plotHeight - (points[i].value - low) / (high - low) * plotHeight;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 3, dot);
    }
    canvas.drawPath(path, line);

    void label(String text, double x, double y,
        {bool alignEnd = false, bool below = false}) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 10,
            color: labelColor,
            fontFamily: AppText.latinFamily,
            fontFamilyFallback: AppText.fallback,
          ),
        ),
        textDirection: direction,
      )..layout();
      final double dx = alignEnd ? x - tp.width : x;
      final double dy = below
          ? (size.height - tp.height)
          : (y - tp.height - 4).clamp(0.0, plotHeight - tp.height);
      tp.paint(canvas, Offset(dx, dy));
    }

    // The dates on the axis: the first, the middle and the last bucket, which
    // is what tells him the shape in between rather than the ends alone.
    label(_date(points.first.at), 0, 0, below: true);
    label(_date(points.last.at), size.width, 0,
        alignEnd: true, below: true);
    if (points.length > 2) {
      final int middle = points.length ~/ 2;
      label(_date(points[middle].at), size.width / 2, 0, below: true);
    }
  }

  static const List<String> _months = <String>[
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  /// A date in the words the sheet uses, at the precision the scale needs.
  String _date(DateTime d) {
    final String month = _months[d.month - 1];
    return switch (scale) {
      ChartScale.daily => '${d.day} $month',
      ChartScale.weekly => '${d.day} $month',
      ChartScale.monthly => month,
    };
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.points != points || old.color != color || old.scale != scale;
}
