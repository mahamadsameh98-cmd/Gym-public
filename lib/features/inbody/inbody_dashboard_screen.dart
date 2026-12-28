import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/member_goal_store.dart';
import '../../models/inbody.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../data/inbody/ai_reader.dart';
import 'inbody_capture_screen.dart';
import 'inbody_history_screen.dart';

/// The member's progress, built on his own confirmed weigh-ins.
///
/// The weight he started at, the weight he is at, the weight and muscle he set
/// as his targets, the line between them with his goal drawn across it, and
/// what his body fat and muscle have done along the way. Every figure here
/// comes from a reading he saw and saved; the two targets are the only numbers
/// he types himself, and the app never fills them in for him.
class InBodyDashboardScreen extends StatefulWidget {
  const InBodyDashboardScreen({
    super.key,
    required this.api,
    required this.memberId,
  });

  final ApiClient api;
  final String memberId;

  @override
  State<InBodyDashboardScreen> createState() => _InBodyDashboardScreenState();
}

class _InBodyDashboardScreenState extends State<InBodyDashboardScreen> {
  late Future<List<InBodyReading>> _rows =
      widget.api.inBodyReadings(widget.memberId);
  late Future<MemberGoal> _goal = widget.api.memberGoal(widget.memberId);

  void _reload() {
    setState(() {
      _rows = widget.api.inBodyReadings(widget.memberId);
      _goal = widget.api.memberGoal(widget.memberId);
    });
  }

  Future<void> _editGoal(MemberGoal goal) async {
    final AppTokens t = TokensScope.of(context);
    final TextEditingController weight = TextEditingController(
      text: goal.targetWeight == null ? '' : plainFigure(goal.targetWeight!),
    );
    final TextEditingController muscle = TextEditingController(
      text: goal.targetMuscle == null ? '' : plainFigure(goal.targetMuscle!),
    );
    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.surface,
      showDragHandle: true,
      builder: (BuildContext sheet) => Padding(
        padding: EdgeInsets.only(
          left: AppSpace.lg,
          right: AppSpace.lg,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpace.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('هدفك', style: AppText.title(t, size: 16)),
            const SizedBox(height: 4),
            Text(
              'الرقمين دول إنت اللي بتحددهم، والباقي كله من قراءاتك.',
              style: AppText.caption(t, size: 13),
            ),
            const SizedBox(height: AppSpace.md),
            _GoalField(
              fieldKey: const Key('goal-weight'),
              label: 'الوزن اللي عايز توصله · كجم',
              controller: weight,
              tokens: t,
            ),
            const SizedBox(height: AppSpace.sm),
            _GoalField(
              fieldKey: const Key('goal-muscle'),
              label: 'العضل اللي عايز توصله · كجم',
              controller: muscle,
              tokens: t,
            ),
            const SizedBox(height: AppSpace.md),
            AppButton(
              key: const Key('goal-save'),
              label: 'احفظ',
              onPressed: () async {
                await widget.api.memberGoalSave(
                  widget.memberId,
                  MemberGoal(
                    targetWeight: double.tryParse(weight.text.trim()),
                    targetMuscle: double.tryParse(muscle.text.trim()),
                  ),
                );
                if (sheet.mounted) {
                  Navigator.of(sheet).pop(true);
                }
              },
            ),
          ],
        ),
      ),
    );
    weight.dispose();
    muscle.dispose();
    if (saved == true && mounted) {
      _reload();
    }
  }

  Future<void> _add() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => InBodyCaptureScreen(
            aiReader: GeminiInBodyReader(),
          api: widget.api,
          memberId: widget.memberId,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<InBodyReading>>(
          future: _rows,
          builder: (BuildContext context,
              AsyncSnapshot<List<InBodyReading>> snap) {
            final List<InBodyReading> rows =
                snap.data ?? const <InBodyReading>[];
            return FutureBuilder<MemberGoal>(
              future: _goal,
              builder:
                  (BuildContext context, AsyncSnapshot<MemberGoal> gsnap) {
                final MemberGoal goal = gsnap.data ?? const MemberGoal();
                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.lg,
                  ),
                  children: <Widget>[
                    const ScreenHeader(
                      title: 'تقدّمك',
                      subtitle: 'من قراءات إن بودي اللي حفظتها',
                      premium: true,
                    ),
                    const SizedBox(height: AppSpace.md),
                    if (rows.isEmpty)
                      SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'التقدّم بيبدأ من أول قراءة.',
                              key: const Key('inbody-dashboard-empty'),
                              style: AppText.title(t, size: 14),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'اقرا تقرير إن بودي، راجع الأرقام، واحفظهم — '
                              'وبعدها هتلاقي هنا وزنك والنسبة والعضل بيتغيروا '
                              'مع الوقت.',
                              style: AppText.meta(t, size: 13),
                            ),
                            const SizedBox(height: AppSpace.md),
                            AppButton(
                              key: const Key('inbody-dashboard-first'),
                              label: 'اقرا أول قراءة',
                              onPressed: _add,
                            ),
                          ],
                        ),
                      )
                    else ...<Widget>[
                      _Top(
                        rows: rows,
                        goal: goal,
                        tokens: t,
                        onEditGoal: () => _editGoal(goal),
                      ),
                      const SizedBox(height: AppSpace.md),
                      SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('الوزن مع الوقت',
                                style: AppText.title(t, size: 14)),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 168,
                              child: CustomPaint(
                                key: const Key('inbody-weight-chart'),
                                painter: _WeightLine(
                                  points: <double>[
                                    for (final InBodyReading r in rows)
                                      if (r.of(InBodyField.weight)
                                          case final double w)
                                        w,
                                  ],
                                  dates: <DateTime>[
                                    for (final InBodyReading r in rows)
                                      if (r.of(InBodyField.weight) != null) r.at,
                                  ],
                                  target: goal.targetWeight,
                                  line: t.accent,
                                  muted: t.borderStrong,
                                  text: t.textMuted,
                                ),
                                size: Size.infinite,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      _Body(rows: rows, goal: goal, tokens: t),
                      const SizedBox(height: AppSpace.md),
                      AppButton(
                        key: const Key('inbody-dashboard-add'),
                        label: 'اقرا قراءة جديدة',
                        tone: AppButtonTone.outline,
                        onPressed: _add,
                      ),
                      const SizedBox(height: AppSpace.sm),
                      // The history is where two readings are compared, and
                      // until now nothing opened it.
                      AppButton(
                        key: const Key('inbody-dashboard-history'),
                        label: 'كل القراءات والمقارنة',
                        tone: AppButtonTone.outline,
                        arrow: false,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (BuildContext _) => InBodyHistoryScreen(
                              api: widget.api,
                              memberId: widget.memberId,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Now against the two numbers he set: weight, and muscle.
class _Top extends StatelessWidget {
  const _Top({
    required this.rows,
    required this.goal,
    required this.tokens,
    required this.onEditGoal,
  });

  final List<InBodyReading> rows;
  final MemberGoal goal;
  final AppTokens tokens;
  final VoidCallback onEditGoal;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text('وزنك وعضلك', style: AppText.title(t, size: 14)),
              ),
              GestureDetector(
                key: const Key('inbody-edit-goal'),
                onTap: onEditGoal,
                child: Text(
                  goal.isEmpty ? 'حدد هدفك' : 'عدّل هدفك',
                  style: AppText.caption(t, size: 13)
                      .copyWith(color: t.accent, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _GoalRow(
            field: InBodyField.weight,
            rows: rows,
            target: goal.targetWeight,
            tokens: t,
          ),
          const Divider(height: 22),
          _GoalRow(
            field: InBodyField.skeletalMuscle,
            rows: rows,
            target: goal.targetMuscle,
            tokens: t,
          ),
        ],
      ),
    );
  }
}

/// One figure, from where he started to where he is, against the number he set.
class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.field,
    required this.rows,
    required this.target,
    required this.tokens,
  });

  final InBodyField field;
  final List<InBodyReading> rows;
  final double? target;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    final double? first = rows.first.of(field);
    final double? now = rows.last.of(field);
    final String unit = field.unit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(field.label, style: AppText.title(t, size: 13)),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: _Stat(
                label: 'بدأت من',
                value: first == null ? '—' : '${plainFigure(first)} $unit',
                tokens: t,
              ),
            ),
            Expanded(
              child: _Stat(
                label: 'دلوقتي',
                value: now == null ? '—' : '${plainFigure(now)} $unit',
                tokens: t,
                strong: true,
              ),
            ),
            Expanded(
              child: _Stat(
                label: 'هدفك',
                value: target == null ? '—' : '${plainFigure(target!)} $unit',
                tokens: t,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (target == null)
          Text(
            'حدد هدف ${field.label} وهنحسبلك فاضل كام',
            key: Key('inbody-goal-unset-${field.name}'),
            style: AppText.caption(t, size: 13),
          )
        else if (now != null)
          Text(
            _leftLine(field, now, target!),
            key: Key('inbody-left-${field.name}'),
            style: AppText.label(t, size: 13),
          ),
      ],
    );
  }

  static String _leftLine(InBodyField field, double now, double target) {
    final double diff = target - now;
    final String unit = field.unit;
    if (diff.abs() < 0.05) {
      return field == InBodyField.weight
          ? 'وصلت للوزن اللي هدفك عليه.'
          : 'وصلت للعضل اللي هدفك عليه.';
    }
    final String amount = '${plainFigure(diff.abs())} $unit';
    if (field == InBodyField.weight) {
      return diff < 0 ? 'فاضل $amount تنزلهم' : 'فاضل $amount تطلعهم';
    }
    return diff > 0 ? 'فاضل $amount تزوّدهم' : 'فاضل $amount تنزلهم';
  }
}

/// The change in each figure, coloured by one rule.
class _Body extends StatelessWidget {
  const _Body({required this.rows, required this.goal, required this.tokens});

  final List<InBodyReading> rows;
  final MemberGoal goal;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    final InBodyReading first = rows.first;
    final InBodyReading last = rows.last;
    // One rule for every figure: the direction that is good for him is green,
    // the other one is the warm colour, whichever way the number moves. Weight
    // has no good direction of its own, so it follows his target and stays
    // neutral when he has not set one.
    final double? weightFirst = first.of(InBodyField.weight);
    final double? weightTarget = goal.targetWeight;
    final bool? weightGoodWhenUp =
        (weightFirst == null || weightTarget == null)
            ? null
            : weightTarget > weightFirst;
    final double? muscleNow = last.of(InBodyField.skeletalMuscle);
    final double? muscleTarget = goal.targetMuscle;
    final bool muscleGoodWhenUp = (muscleTarget == null || muscleNow == null)
        ? true
        : muscleTarget > muscleNow;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('جسمك', style: AppText.title(t, size: 14)),
          const SizedBox(height: 8),
          _Change(
            label: InBodyField.bodyFatPercent.label,
            unit: InBodyField.bodyFatPercent.unit,
            first: first.of(InBodyField.bodyFatPercent),
            now: last.of(InBodyField.bodyFatPercent),
            goodWhenUp: false,
            tokens: t,
          ),
          const SizedBox(height: 10),
          _Change(
            label: InBodyField.skeletalMuscle.label,
            unit: InBodyField.skeletalMuscle.unit,
            first: first.of(InBodyField.skeletalMuscle),
            now: muscleNow,
            goodWhenUp: muscleGoodWhenUp,
            tokens: t,
          ),
          const SizedBox(height: 10),
          _Change(
            label: 'نسبة العضل من وزنك',
            unit: '%',
            first: _muscleShare(first),
            now: _muscleShare(last),
            goodWhenUp: true,
            tokens: t,
          ),
          const SizedBox(height: 10),
          _Change(
            label: InBodyField.weight.label,
            unit: InBodyField.weight.unit,
            first: weightFirst,
            now: last.of(InBodyField.weight),
            goodWhenUp: weightGoodWhenUp,
            tokens: t,
          ),
        ],
      ),
    );
  }

  static double? _muscleShare(InBodyReading r) {
    final double? w = r.of(InBodyField.weight);
    final double? m = r.of(InBodyField.skeletalMuscle);
    if (w == null || m == null || w == 0) {
      return null;
    }
    return double.parse((m / w * 100).toStringAsFixed(1));
  }
}

class _Change extends StatelessWidget {
  const _Change({
    required this.label,
    required this.unit,
    required this.first,
    required this.now,
    required this.goodWhenUp,
    required this.tokens,
  });

  final String label;
  final String unit;
  final double? first;
  final double? now;

  /// Which direction is good for him. Null means the app has no basis to judge,
  /// so the change is shown plainly and not coloured at all.
  final bool? goodWhenUp;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    final double? change =
        (first == null || now == null) ? null : now! - first!;
    Color? tone;
    if (change != null && change.abs() >= 0.05 && goodWhenUp != null) {
      final bool good = (change > 0) == goodWhenUp!;
      tone = good ? t.success : t.accent;
    }
    return Row(
      children: <Widget>[
        Expanded(child: Text(label, style: AppText.body(t, size: 12.5))),
        Text(
          now == null
              ? '—'
              : '${plainFigure(now!)}${unit.isEmpty ? '' : ' $unit'}',
          style: AppText.label(t, size: 14),
        ),
        const SizedBox(width: 8),
        if (change != null && change.abs() >= 0.05)
          Text(
            // The sign belongs on the left of the number in both directions.
            ltr('${change > 0 ? '+' : '−'}${plainFigure(change.abs())}'),
            style: AppText.caption(t, size: 13).copyWith(
              color: tone ?? t.textMuted,
              fontWeight: tone == null ? FontWeight.w500 : FontWeight.w700,
            ),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.tokens,
    this.strong = false,
  });

  final String label;
  final String value;
  final AppTokens tokens;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppText.caption(t, size: 13)),
        const SizedBox(height: 2),
        Text(
          value,
          style: strong ? AppText.h1(t, size: 17) : AppText.label(t, size: 14),
        ),
      ],
    );
  }
}

class _GoalField extends StatelessWidget {
  const _GoalField({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.tokens,
  });

  final Key fieldKey;
  final String label;
  final TextEditingController controller;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppText.caption(t, size: 13)),
        const SizedBox(height: 4),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: AppText.body(t, size: 13),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: t.background,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: t.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: t.borderStrong),
            ),
          ),
        ),
      ],
    );
  }
}

/// The weight line, drawn from the readings themselves.
///
/// The dates sit under the first and the last point, and the target is a dashed
/// line with its value on it, so the distance between his line and his goal is
/// something he can see rather than a sentence he has to read.
class _WeightLine extends CustomPainter {
  const _WeightLine({
    required this.points,
    required this.dates,
    required this.target,
    required this.line,
    required this.muted,
    required this.text,
  });

  final List<double> points;
  final List<DateTime> dates;
  final double? target;
  final Color line;
  final Color muted;
  final Color text;

  static const double _axis = 26;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      return;
    }
    final double plotHeight = size.height - _axis;
    final List<double> all = <double>[
      ...points,
      if (target != null) target!,
    ];
    double min = all.reduce((double a, double b) => a < b ? a : b);
    double max = all.reduce((double a, double b) => a > b ? a : b);
    if ((max - min).abs() < 0.5) {
      min -= 1;
      max += 1;
    }
    const double pad = 10;
    double x(int i) => points.length == 1
        ? size.width / 2
        : pad + (size.width - pad * 2) * (i / (points.length - 1));
    double y(double v) =>
        plotHeight - pad - (plotHeight - pad * 2) * ((v - min) / (max - min));

    // The goal, as a dashed line with its value at its right end.
    if (target != null) {
      final Paint dash = Paint()
        ..color = muted
        ..strokeWidth = 1.2;
      double cursor = 0;
      final double gy = y(target!);
      while (cursor < size.width) {
        canvas.drawLine(Offset(cursor, gy), Offset(cursor + 5, gy), dash);
        cursor += 9;
      }
      _label(
        canvas,
        'الهدف ${plainFigure(target!)}',
        Offset(size.width, gy - 12),
        alignRight: true,
      );
    }

    final Path path = Path();
    for (int i = 0; i < points.length; i++) {
      final Offset p = Offset(x(i), y(points[i]));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    final Paint dot = Paint()..color = line;
    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(Offset(x(i), y(points[i])), 3, dot);
    }

    // The dates: the first and the last always, every one of them when there
    // are few enough points to fit.
    final bool allDates = points.length <= 4;
    for (int i = 0; i < points.length; i++) {
      final bool show = allDates || i == 0 || i == points.length - 1;
      if (!show || i >= dates.length) {
        continue;
      }
      _label(
        canvas,
        shortDate(dates[i]),
        Offset(x(i), plotHeight + 4),
        alignRight: i == points.length - 1,
        center: !allDates && i == 0,
      );
    }
  }

  void _label(
    Canvas canvas,
    String value,
    Offset at, {
    bool alignRight = false,
    bool center = false,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: text, fontSize: 9.5),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    double dx = at.dx;
    if (alignRight) {
      dx -= painter.width;
    } else if (!center) {
      dx = at.dx;
    } else {
      dx -= painter.width / 2;
    }
    painter.paint(canvas, Offset(dx, at.dy));
  }

  @override
  bool shouldRepaint(_WeightLine old) =>
      old.points != points || old.target != target;
}
