// What counts as a workout.
//
// The fault this guards is the one that flatters a member: a session he opened
// and left counted as a workout, so the chart rises whether he trains or not.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/progress/workout_analytics_screen.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

WorkoutResult _w(String id, DateTime at,
        {bool finished = true, List<String> done = const <String>['سكوات']}) =>
    WorkoutResult(
      id: id,
      title: 'تمرين $id',
      at: at,
      done: done,
      skipped: const <String>[],
      total: 4,
      finished: finished,
    );

String _plain(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '');

Future<void> _pump(WidgetTester tester, MockApiClient api,
    {String memberId = 'm-1'}) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: WorkoutAnalyticsScreen(api: api, memberId: memberId),
    ),
  ));
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a session that was opened and left is not a workout', () {
    final List<WorkoutResult> all = <WorkoutResult>[
      _w('a', DateTime(2026, 12, 20)),
      _w('b', DateTime(2026, 12, 21), finished: false),
      _w('c', DateTime(2026, 12, 22), done: const <String>[]),
    ];

    expect(completedWorkouts(all).map((WorkoutResult w) => w.id), <String>['a']);
  });

  test('two sessions in one day are two workouts and one training day', () {
    final List<WorkoutResult> done = completedWorkouts(<WorkoutResult>[
      _w('a', DateTime(2026, 12, 20, 7)),
      _w('b', DateTime(2026, 12, 20, 19)),
      _w('c', DateTime(2026, 12, 18)),
    ]);

    expect(done.length, 3);
    expect(trainingDays(done).length, 2);
  });

  test('the week buckets are the last eight weeks, oldest first', () {
    final DateTime now = DateTime(2026, 12, 22);
    final List<int> weeks = sessionsPerWeek(
      completedWorkouts(<WorkoutResult>[
        _w('today', DateTime(2026, 12, 22)),
        _w('lastWeek', DateTime(2026, 12, 15)),
        _w('longAgo', DateTime(2026, 9, 1)),
      ]),
      now,
      8,
    );

    expect(weeks.length, 8);
    expect(weeks.last, 1);
    expect(weeks[6], 1);
    // The empty weeks are in the list as zeroes, not missing: the chart draws
    // them, because a week he rested is part of the picture.
    expect(weeks.where((int w) => w == 0).length, 6);
    // A session from months ago is outside the window and is not drawn.
    expect(weeks.reduce((int a, int b) => a + b), 2);
  });

  testWidgets('with nothing finished the screen says so', (
    WidgetTester tester,
  ) async {
    await _pump(tester, MockApiClient(latency: Duration.zero));

    expect(find.byKey(const Key('workout-analytics-empty')), findsOneWidget);
    expect(find.byKey(const Key('workout-analytics-chart')), findsNothing);
  });

  testWidgets('the numbers are the completed sessions, and no duration is '
      'invented', (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String me = (await api.currentMember()).id;
    await api.saveWorkoutResult(me, _w('a', DateTime.now()));
    await api.saveWorkoutResult(
        me,
        _w('b', DateTime.now().subtract(const Duration(days: 3)),
            finished: false));
    await _pump(tester, api, memberId: me);

    final Text total =
        tester.widget<Text>(find.byKey(const Key('workout-analytics-total')));
    expect(_plain(total.data!), '1');

    // The record has no duration, so the screen says that rather than putting
    // a made-up number beside a real one.
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    expect(find.byKey(const Key('workout-analytics-no-duration')),
        findsOneWidget);
  });
}
