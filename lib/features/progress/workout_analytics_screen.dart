import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/training.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// Sessions that actually happened.
///
/// The record says whether a session was finished and how many exercises were
/// ticked off. A session he opened and left is not a workout, so it never
/// counts here: a number that grows because the app was opened is a number that
/// flatters him and teaches him nothing.
List<WorkoutResult> completedWorkouts(List<WorkoutResult> all) {
  final List<WorkoutResult> rows =
      all.where((WorkoutResult w) => w.counts).toList()
        ..sort((WorkoutResult a, WorkoutResult b) => b.at.compareTo(a.at));
  return rows;
}

/// The days he trained, newest first, one entry per calendar day.
List<DateTime> trainingDays(List<WorkoutResult> completed) {
  final Set<String> seen = <String>{};
  final List<DateTime> days = <DateTime>[];
  for (final WorkoutResult w in completed) {
    final DateTime day = DateTime(w.at.year, w.at.month, w.at.day);
    final String key = '${day.year}-${day.month}-${day.day}';
    if (seen.add(key)) {
      days.add(day);
    }
  }
  days.sort((DateTime a, DateTime b) => b.compareTo(a));
  return days;
}

/// How many completed sessions fall in each of the last [weeks] weeks.
///
/// Oldest first, so a bar chart reads left to right as time passing. The last
/// bucket is the week we are in, counted to today rather than to its end.
List<int> sessionsPerWeek(
  List<WorkoutResult> completed,
  DateTime now,
  int weeks,
) {
  final DateTime today = DateTime(now.year, now.month, now.day);
  final List<int> counts = List<int>.filled(weeks, 0);
  for (final WorkoutResult w in completed) {
    final DateTime day = DateTime(w.at.year, w.at.month, w.at.day);
    final int daysAgo = today.difference(day).inDays;
    if (daysAgo < 0) {
      continue;
    }
    final int bucket = weeks - 1 - (daysAgo ~/ 7);
    if (bucket < 0) {
      continue;
    }
    counts[bucket] += 1;
  }
  return counts;
}

/// تحليل التمارين: كم مرة فعلا تمرنت، ومتى.
///
/// The brief asks for total and average session length. The record does not
/// carry a duration, so this screen does not show one: a made-up number beside
/// a real one is the thing that makes a member stop trusting the screen.
class WorkoutAnalyticsScreen extends StatefulWidget {
  const WorkoutAnalyticsScreen({
    super.key,
    required this.api,
    required this.memberId,
  });

  final ApiClient api;
  final String memberId;

  @override
  State<WorkoutAnalyticsScreen> createState() => _WorkoutAnalyticsScreenState();
}

class _WorkoutAnalyticsScreenState extends State<WorkoutAnalyticsScreen> {
  late final Future<List<WorkoutResult>> _history =
      widget.api.workoutHistory(widget.memberId);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final DateTime now = DateTime.now();
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<WorkoutResult>>(
          future: _history,
          builder: (BuildContext context,
              AsyncSnapshot<List<WorkoutResult>> snap) {
            final List<WorkoutResult>? all = snap.data;
            final List<WorkoutResult> done =
                all == null ? const <WorkoutResult>[] : completedWorkouts(all);
            final List<DateTime> days = trainingDays(done);
            final List<int> weeks = sessionsPerWeek(done, now, 8);
            final int lastEight = weeks.fold<int>(0, (int a, int b) => a + b);
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                0,
                AppSpace.lg,
                AppSpace.lg,
              ),
              children: <Widget>[
                const ScreenHeader(
                  title: 'تحليل التمارين',
                  subtitle: 'التمارين اللي خلصتها، مش اللي فتحتها',
                  premium: true,
                ),
                const SizedBox(height: AppSpace.md),
                if (all == null)
                  SurfaceCard(
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: t.action),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Text('بنجيب تمارينك', style: AppText.meta(t)),
                      ],
                    ),
                  )
                else if (done.isEmpty)
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('لسه مفيش تمرين مكتمل',
                            style: AppText.title(t, size: 16)),
                        const SizedBox(height: 4),
                        Text(
                          'أول ما تخلص تمرين وتحفظه، هيظهر هنا مع عدد التمارين '
                          'في الأسبوع.',
                          key: const Key('workout-analytics-empty'),
                          style: AppText.meta(t, size: 13),
                        ),
                      ],
                    ),
                  )
                else ...<Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _stat(t, 'تمارين مكتملة',
                            ltr('${done.length}'), 'workout-analytics-total'),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: _stat(t, 'أيام تمرين', ltr('${days.length}'),
                            'workout-analytics-days'),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: _stat(
                          t,
                          'في الأسبوع',
                          ltr((lastEight / 8).toStringAsFixed(1)),
                          'workout-analytics-average',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.lg),
                  SurfaceCard(
                    key: const Key('workout-analytics-chart'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('آخر 8 أسابيع', style: AppText.label(t, size: 13)),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 90,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              for (int i = 0; i < weeks.length; i++)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 3),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: <Widget>[
                                        Text(
                                          ltr('${weeks[i]}'),
                                          key: Key('workout-week-label-$i'),
                                          style: AppText.meta(t, size: 10)
                                              .copyWith(
                                            color: weeks[i] == 0
                                                ? t.textMuted
                                                : t.text,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        // Every week is drawn, including the
                                        // empty ones: a column that vanishes
                                        // when he rested turns five weeks of
                                        // training in eight into five weeks in
                                        // five, and the gap is the most useful
                                        // thing on the chart.
                                        Container(
                                          key: Key('workout-week-$i'),
                                          height: 64,
                                          alignment: Alignment.bottomCenter,
                                          decoration: BoxDecoration(
                                            color: t.surface,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            border: Border.all(color: t.border),
                                          ),
                                          child: weeks[i] == 0
                                              ? null
                                              : FractionallySizedBox(
                                                  heightFactor: (weeks[i] /
                                                          (weeks.reduce(
                                                              (int a, int b) =>
                                                                  a > b ? a : b)))
                                                      .clamp(0.08, 1.0),
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      color: t.action,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              4),
                                                    ),
                                                  ),
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        // Which end is now, said in words: a row of bars in
                        // a right-to-left screen can be read from either end,
                        // and a chart whose direction depends on the reader is
                        // a chart that says two different things.
                        Text(
                          'كل عمود أسبوع. على اليمين الأقدم، وعلى الشمال '
                          'الأسبوع الحالي.',
                          key: const Key('workout-analytics-axis'),
                          style: AppText.meta(t, size: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('آخر تمارين', style: AppText.label(t, size: 13)),
                        const SizedBox(height: 6),
                        for (final WorkoutResult w in done.take(6))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(w.title,
                                      style: AppText.label(t, size: 13)),
                                ),
                                Text(
                                  '${shortDate(w.at)} · '
                                  '${ltr('${w.done.length}')} من '
                                  '${ltr('${w.total}')}',
                                  style: AppText.meta(t, size: 12),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    'مدة التمرين مش متسجلة في بيانات التمارين، فمفيش رقم ليها هنا.',
                    key: const Key('workout-analytics-no-duration'),
                    style: AppText.meta(t, size: 12),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stat(AppTokens t, String label, String value, String key) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppText.caption(t, size: 12)),
          const SizedBox(height: 2),
          Text(value, key: Key(key), style: AppText.h1(t, size: 24)),
        ],
      ),
    );
  }
}
