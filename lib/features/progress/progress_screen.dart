import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/goals/goal_engine.dart';
import '../../data/goals/goal_store.dart';
import '../../data/inbody/inbody_store.dart';
import '../../models/inbody.dart';
import '../../models/member.dart';
import '../../models/visit.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../data/inbody/ai_reader.dart';
import '../food/meal_log_screen.dart';
import '../inbody/inbody_capture_screen.dart';
import 'achievements_screen.dart';
import 'body_analytics_screen.dart';
import 'goal_questionnaire_screen.dart';
import 'rest_timer_card.dart';

/// "تقدّمي": one screen that answers "how far am I from the goal".
///
/// The order is the design he picked: the goal first, with the ring carrying
/// the percentage of it, then the direction over eight weeks, then his numbers
/// as four small tiles, then the last scan. Everything else lives one tap away:
/// achievements, the full scan history, and the visits log.
///
/// Nothing here is invented. With no goal the card asks for one; with one
/// reading there are no deltas, only the numbers; with no readings the tiles
/// say so instead of showing a zero.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({
    super.key,
    required this.api,
    this.goalStore,
    this.inBodyStore,
  });

  final ApiClient api;

  /// Injectable so a test can hold the goal and the readings still.
  final GoalStore? goalStore;
  final InBodyStore? inBodyStore;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late GoalStore _goals = widget.goalStore ?? PrefsGoalStore();
  late InBodyStore _scans = widget.inBodyStore ?? PrefsInBodyStore();
  late Future<_Progress> _data = _load();

  Future<_Progress> _load() async {
    final Member member = await widget.api.currentMember();
    final List<Visit> visits = await widget.api.visits(member.id);
    final StoredGoal? goal = await _goals.read();
    final List<InBodyReading> readings = await _scans.read(member.id);
    return _Progress(
      visits: visits,
      member: member,
      goal: goal,
      readings: readings,
    );
  }

  void _reload() => setState(() => _data = _load());

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<_Progress>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<_Progress> snap) {
            final _Progress? data = snap.data;
            if (data == null) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.xxl),
                children: const <Widget>[
                  Skeleton(height: 150, radius: AppRadius.card),
                  SizedBox(height: AppSpace.lg),
                  Skeleton(height: 18, width: 140),
                  SizedBox(height: AppSpace.md),
                  Skeleton(height: 80, radius: AppRadius.card),
                  SizedBox(height: AppSpace.lg),
                  Skeleton(height: 18, width: 100),
                  SizedBox(height: AppSpace.md),
                  Skeleton(height: 160, radius: AppRadius.card),
                ],
              );
            }
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                StaggeredIn(
                  index: 0,
                  child: ScreenHeader(
                    title: 'تقدّمي',
                    subtitle: 'آخر 8 أسابيع',
                    trailing: _streakPill(t, data.streak),
                  ),
                ),
                StaggeredIn(index: 1, child: _goalCard(t, data)),
                // The rest between sets, under the ring he already looks at:
                // a timer in a separate screen is a timer he will not open with
                // a phone in one hand.
                StaggeredIn(
                  index: 1,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                    child: RestTimerCard(memberId: data.member.id),
                  ),
                ),
                StaggeredIn(index: 2, child: _sectionTitle(t, 'آخر 8 أسابيع')),
                StaggeredIn(index: 3, child: _weekStrip(t, data)),
                StaggeredIn(index: 4, child: _sectionTitle(t, 'أرقامك')),
                StaggeredIn(index: 5, child: _numbers(t, data)),
                StaggeredIn(index: 6, child: _sectionTitle(t, 'آخر قياس')),
                StaggeredIn(index: 7, child: _lastScan(t, data)),
                const SizedBox(height: AppSpace.lg),
                StaggeredIn(index: 9, child: _mealLogCard(t, data)),
                const SizedBox(height: AppSpace.lg),
                StaggeredIn(index: 8, child: _badges(t, data)),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _pad(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: child,
      );

  Widget _sectionTitle(AppTokens t, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.sm),
        child: Text(text, style: AppText.label(t, size: 14)),
      );

  Widget _streakPill(AppTokens t, int streak) {
    if (streak <= 0) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: t.actionSoft,
        borderRadius: AppRadius.pillAll,
      ),
      child: Row(
        children: <Widget>[
          GymIcon(GymIcons.flame, size: 14, color: t.action),
          const SizedBox(width: 6),
          Text(countLabel(streak, 'أيام', 'يوم', 'يومين'),
              style: AppText.caption(t, size: 12).copyWith(color: t.action)),
        ],
      ),
    );
  }

  /// The goal, and the ring that carries it.
  ///
  /// The ring is the percentage of the way from where he started to where he
  /// said he wants to be, in whichever direction that is. The number inside is
  /// the pair it came from, so the percentage can always be checked against the
  /// two numbers it was made from.
  Widget _goalCard(AppTokens t, _Progress data) {
    final StoredGoal? goal = data.goal;
    if (goal == null) {
      return _pad(Container(
        padding: const EdgeInsets.all(AppSpace.xl),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('لسه محددتش هدفك',
                style: AppText.label(t, size: 15).copyWith(color: t.text)),
            const SizedBox(height: 6),
            Text(
              'الهدف هو اللي بيحدد السعرات والبروتين، والدايرة هنا بتقيس '
              'إنت وصلت فين فيه.',
              style: AppText.caption(t, size: 13).copyWith(height: 1.5),
            ),
            const SizedBox(height: AppSpace.md),
            AppButton(
              label: 'حدد هدفك',
              expand: false,
              height: 44,
              arrow: false,
              onPressed: () => _openGoal(t, data),
            ),
          ],
        ),
      ));
    }

    final double progress = data.goalProgress;
    final bool gaining = goal.inputs.goal == GoalKind.build;
    final String unit = gaining ? 'كجم عضل' : 'كجم';
    final String name = switch (goal.inputs.goal) {
      GoalKind.lose => 'خسارة دهون',
      GoalKind.build => 'بناء عضل',
      GoalKind.hold => 'الحفاظ على الوزن',
    };
    final String left = data.remainingToGoal.toStringAsFixed(1);

    return _pad(Container(
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        gradient: AppGradients.hero(t),
        borderRadius: AppRadius.cardAll,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 92,
            height: 92,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                SizedBox(
                  width: 92,
                  height: 92,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progress),
                    duration: AppMotionOf.of(context, AppMotion.slow),
                    curve: AppMotion.curve,
                    builder: (BuildContext context, double v, Widget? _) =>
                        CircularProgressIndicator(
                      value: v,
                      strokeWidth: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                    ),
                  ),
                ),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '${data.doneKg.toStringAsFixed(1)} / '
                        '${data.totalKg.toStringAsFixed(1)}',
                        style: AppText.label(t, size: 16)
                            .copyWith(color: Colors.white),
                      ),
                      Text('كجم',
                          style: AppText.caption(t, size: 10.5).copyWith(
                              color: Colors.white.withValues(alpha: 0.8))),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('هدفك: $name',
                    style: AppText.label(t, size: 15)
                        .copyWith(color: Colors.white)),
                const SizedBox(height: 4),
                Text('فاضل $left $unit',
                    style: AppText.caption(t, size: 12).copyWith(
                        color: Colors.white.withValues(alpha: 0.85))),
                const SizedBox(height: AppSpace.md),
                // A small white pill on the gradient: the hero's action, not a
                // primary button competing with the number beside it.
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Material(
                    color: Colors.white,
                    borderRadius: AppRadius.pillAll,
                    child: InkWell(
                      borderRadius: AppRadius.pillAll,
                      onTap: () => _openScan(data),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 9),
                        child: Text('قياس جديد',
                            style: AppText.button(t, size: 13)
                                .copyWith(color: t.background)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ));
  }

  /// Eight weeks of visits, one line, no labels: the shape is the information.
  Widget _weekStrip(AppTokens t, _Progress data) {
    final List<int> weeks = data.eightWeeks;
    final int peak = weeks.fold<int>(0, (int m, int w) => w > m ? w : m);
    return _pad(Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            height: 46,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (int i = 0; i < weeks.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Container(
                        height: peak == 0 ? 8 : 8 + (34 * weeks[i] / peak),
                        decoration: BoxDecoration(
                          // The newest week is the first column a reader meets
                          // in RTL, so the list is drawn oldest-first and the
                          // highlight sits on the last one.
                          color: i == weeks.length - 1
                              ? t.action
                              : t.actionSoft,
                          borderRadius: BorderRadius.circular(AppRadius.xs),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(data.weekSentence,
              style: AppText.caption(t, size: 11.5).copyWith(height: 1.5)),
        ],
      ),
    ));
  }

  Widget _numbers(AppTokens t, _Progress data) {
    final InBodyReading? latest = data.latest;
    final InBodyReading? before = data.previous;
    if (latest == null) {
      return _pad(Container(
        padding: const EdgeInsets.all(AppSpace.lg),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: t.border),
        ),
        child: Text(
          'لسه مفيش قياس إن بودي محفوظ. أول ما تقيس، الوزن والدهون والعضلات '
          'هيظهروا هنا.',
          style: AppText.caption(t, size: 13).copyWith(height: 1.5),
        ),
      ));
    }
    final List<Widget> tiles = <Widget>[
      // Which way is good depends on the goal: losing weight is progress when
      // he is losing, and the other way round when he is building.
      _tile(t, 'الوزن', latest.of(InBodyField.weight),
          before?.of(InBodyField.weight),
          decimals: 1,
          unit: 'كجم',
          lowerIsBetter: data.goal?.inputs.goal == GoalKind.lose),
      _tile(t, 'الدهون', latest.of(InBodyField.bodyFatPercent),
          before?.of(InBodyField.bodyFatPercent),
          decimals: 1, unit: '%', lowerIsBetter: true, suffix: '%'),
      _tile(t, 'العضلات', latest.of(InBodyField.skeletalMuscle),
          before?.of(InBodyField.skeletalMuscle),
          decimals: 1, unit: 'كجم'),
      _tile(t, 'نقاط اللياقة', latest.of(InBodyField.inBodyScore),
          before?.of(InBodyField.inBodyScore), decimals: 0, unit: ''),
    ].whereType<Widget>().toList();
    if (tiles.isEmpty) {
      return _pad(Text('القياس الأخير مافيهوش أرقام تتسجل.',
          style: AppText.caption(t, size: 13)));
    }
    return _pad(Column(
      children: <Widget>[
        for (int row = 0; row < tiles.length; row += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: Row(
              children: <Widget>[
                Expanded(child: tiles[row]),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: row + 1 < tiles.length
                      ? tiles[row + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    ));
  }

  /// One number, and its change since the reading before it.
  ///
  /// A field the report did not print is left out entirely: a missing factor is
  /// not a zero, and a tile that says nothing is better than a tile that lies.
  Widget _tile(
    AppTokens t,
    String label,
    double? value,
    double? before, {
    required int decimals,
    required String unit,
    bool lowerIsBetter = false,
    String suffix = '',
  }) {
    if (value == null) {
      return const SizedBox.shrink();
    }
    String? delta;
    Color? deltaColour;
    if (before != null) {
      final double change = value - before;
      if (change.abs() >= (decimals == 0 ? 0.5 : 0.05)) {
        final bool good = lowerIsBetter ? change < 0 : change > 0;
        delta = '${change < 0 ? 'نزل' : 'زاد'} '
            '${change.abs().toStringAsFixed(decimals)}'
            '${unit == '%' ? '%' : ' $unit'} من آخر قياس';
        deltaColour = good ? t.success : t.danger;
      }
    }
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppText.caption(t, size: 11.5)),
          const SizedBox(height: 4),
          CountUp(
            value: value,
            decimals: decimals,
            suffix: suffix,
            style: AppText.h2(t, size: 22),
          ),
          if (delta != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(delta,
                style: AppText.caption(t, size: 11).copyWith(color: deltaColour)),
          ],
        ],
      ),
    );
  }

  Widget _lastScan(AppTokens t, _Progress data) {
    final InBodyReading? latest = data.latest;
    return _pad(InkWell(
      borderRadius: AppRadius.cardAll,
      onTap: latest == null ? null : () => _openAnalytics(data),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: t.actionSoft,
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child:
                  Center(child: GymIcon(GymIcons.chart, size: 17, color: t.action)),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    latest == null
                        ? 'مفيش قياس محفوظ'
                        : 'إن بودي، ${dayMonth(latest.at)}',
                    style: AppText.label(t, size: 13.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    latest == null
                        ? 'أول قياس يفتح السجل'
                        : data.latestSummary,
                    style: AppText.caption(t, size: 11.5).copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
            if (latest != null)
              GymIcon(GymIcons.chevron, size: 16, color: t.textFaint),
          ],
        ),
      ),
    ));
  }

  /// The food door: one row, and it opens the day's log.
  Widget _mealLogCard(AppTokens t, _Progress data) {
    return _pad(GestureDetector(
      key: const Key('progress-meal-log'),
      onTap: () => _openMealLog(data),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: t.actionSoft,
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Center(
                  child: GymIcon(GymIcons.nutrition, size: 17, color: t.action)),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('سجل الأكل', style: AppText.label(t, size: 13.5)),
                  const SizedBox(height: 2),
                  Text(
                    'دوّر على أي أكل بالعربي أو الإنجليزي، حط الجرام، وشوف '
                    'سعرات النهاردة',
                    style: AppText.caption(t, size: 11.5).copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
            GymIcon(GymIcons.chevron, size: 16, color: t.textFaint),
          ],
        ),
      ),
    ));
  }

  Widget _badges(AppTokens t, _Progress data) {
    return _pad(Row(
      children: <Widget>[
        for (final GymIconData icon in <GymIconData>[
          GymIcons.flame,
          GymIcons.dumbbell,
          GymIcons.star,
          GymIcons.heart,
        ])
          Padding(
            padding: const EdgeInsets.only(left: AppSpace.sm),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(AppRadius.xs),
                border: Border.all(color: t.border),
              ),
              child: Center(child: GymIcon(icon, size: 18, color: t.textFaint)),
            ),
          ),
        const Spacer(),
        Text('كل الأوسمة',
            style: AppText.caption(t, size: 12.5).copyWith(color: t.action)),
        const SizedBox(width: 4),
        GymIcon(GymIcons.chevron, size: 14, color: t.action),
      ],
    ));
  }

  Future<void> _openGoal(AppTokens t, _Progress data) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => GoalQuestionnaireScreen(
        store: _goals,
        startingWeightKg: data.latest?.of(InBodyField.weight),
        startingBodyFatPercent: data.latest?.of(InBodyField.bodyFatPercent),
        scanDate: data.latest?.at,
      ),
    ));
    _reload();
  }

  Future<void> _openMealLog(_Progress data) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MealLogScreen(memberId: data.member.id),
    ));
    _reload();
  }

  Future<void> _openScan(_Progress data) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => InBodyCaptureScreen(
        api: widget.api,
        memberId: data.member.id,
        // The same reader every other door hands in. A screen that forgot it
        // was a member who never saw the AI option at all.
        aiReader: GeminiInBodyReader(),
      ),
    ));
    _reload();
  }

  void _openAnalytics(_Progress data) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BodyAnalyticsScreen(
        api: widget.api,
        memberId: data.member.id,
      ),
    ));
  }
}

class _Progress {
  _Progress({
    required this.visits,
    required this.member,
    required this.goal,
    required this.readings,
  });

  final List<Visit> visits;
  final Member member;
  final StoredGoal? goal;
  final List<InBodyReading> readings;

  InBodyReading? get latest => readings.isEmpty ? null : readings.last;
  InBodyReading? get previous =>
      readings.length < 2 ? null : readings[readings.length - 2];

  int get streak => visitStreak(visits.map((Visit v) => v.startedAt));

  /// Visits per week for the last eight, oldest first.
  List<int> get eightWeeks {
    final List<int> out = List<int>.filled(8, 0);
    final DateTime now = DateTime.now();
    for (final Visit v in visits) {
      final int bucket = now.difference(v.startedAt).inDays ~/ 7;
      if (bucket >= 0 && bucket < 8) {
        out[7 - bucket]++;
      }
    }
    return out;
  }

  String get weekSentence {
    final List<int> weeks = eightWeeks;
    final int total = weeks.fold<int>(0, (int a, int b) => a + b);
    final int best = weeks.fold<int>(0, (int m, int w) => w > m ? w : m);
    final double avg = total / weeks.length;
    return 'متوسط ${avg.toStringAsFixed(1)} زيارة في الأسبوع  ·  '
        'أحسن أسبوع: $best';
  }

  /// How far along the goal he is, 0 to 1.
  ///
  /// From the weight he gave when he set it to the weight he aimed at, measured
  /// against his latest scan. Both directions use the same arithmetic: for a
  /// gain the target is the larger number, so the ratio is still "how much of
  /// the way".
  double get goalProgress {
    final StoredGoal? g = goal;
    if (g == null) {
      return 0;
    }
    final double start = g.inputs.weightKg;
    final double target = g.inputs.targetKg ?? start;
    final double now = latest?.of(InBodyField.weight) ?? start;
    final double span = target - start;
    if (span.abs() < 0.01) {
      return now == target ? 1 : 0;
    }
    return ((now - start) / span).clamp(0.0, 1.0);
  }

  /// The kilograms covered so far, and the whole distance.
  double get totalKg {
    final StoredGoal? g = goal;
    if (g == null) {
      return 0;
    }
    return (g.inputs.targetKg! - g.inputs.weightKg).abs();
  }

  double get doneKg {
    final StoredGoal? g = goal;
    if (g == null) {
      return 0;
    }
    return (totalKg * goalProgress);
  }

  double get remainingToGoal => (totalKg - doneKg).abs();

  String get latestSummary {
    final InBodyReading? r = latest;
    if (r == null) {
      return '';
    }
    final List<String> parts = <String>[];
    final double? w = r.of(InBodyField.weight);
    final double? f = r.of(InBodyField.bodyFatPercent);
    final double? m = r.of(InBodyField.skeletalMuscle);
    if (w != null) {
      parts.add('الوزن ${w.toStringAsFixed(1)} كجم');
    }
    if (f != null) {
      parts.add('الدهون ${f.toStringAsFixed(1)}%');
    }
    if (m != null) {
      parts.add('العضلات ${m.toStringAsFixed(1)} كجم');
    }
    return parts.join('  ·  ');
  }
}
