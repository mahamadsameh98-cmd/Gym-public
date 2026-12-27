// Achievements are counted from what he did.
//
// The fault this guards is the flattering one: an achievement that unlocks
// because a screen was opened, or a streak that counts a gap as if it were a
// day. Every unlocked date here is the date the thing that completed it
// happened, not the date the screen was drawn.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/progress/achievements_screen.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/models/visit.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

WorkoutResult _w(String id, DateTime at, {int done = 4}) => WorkoutResult(
      id: id,
      title: 'تمرين',
      at: at,
      done: List<String>.generate(done, (int i) => 'تمرين $i'),
      skipped: const <String>[],
      total: 6,
      finished: true,
    );

Achievement _byId(List<Achievement> rows, String id) =>
    rows.firstWhere((Achievement a) => a.id == id);

Future<void> _pump(WidgetTester tester, MockApiClient api, String me) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AchievementsScreen(api: api, memberId: me),
    ),
  ));
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('nothing unlocked with no records, and no date invented', () {
    final List<Achievement> rows =
        achievementsFor(workouts: <WorkoutResult>[], visits: <Visit>[]);
    expect(rows.every((Achievement a) => !a.unlocked), isTrue);
    expect(rows.every((Achievement a) => a.unlockedAt == null), isTrue);
  });

  test('the first workout unlocks on the day it happened', () {
    final List<Achievement> rows = achievementsFor(
      workouts: <WorkoutResult>[_w('a', DateTime(2026, 12, 3))],
      visits: <Visit>[],
    );
    final Achievement first = _byId(rows, 'first-workout');
    expect(first.unlocked, isTrue);
    expect(first.unlockedAt, DateTime(2026, 12, 3));

    final Achievement ten = _byId(rows, 'ten-workouts');
    expect(ten.unlocked, isFalse);
    expect(ten.progress, 1);
  });

  test('ten workouts unlock on the tenth, not before', () {
    final List<WorkoutResult> workouts = <WorkoutResult>[
      for (int i = 0; i < 10; i++)
        _w('w$i', DateTime(2026, 11, 1 + i)),
    ];
    final List<Achievement> rows =
        achievementsFor(workouts: workouts, visits: <Visit>[]);
    final Achievement ten = _byId(rows, 'ten-workouts');
    expect(ten.unlocked, isTrue);
    expect(ten.unlockedAt, DateTime(2026, 11, 10));
  });

  test('a streak counts consecutive days and stops at a gap', () {
    final List<WorkoutResult> workouts = <WorkoutResult>[
      _w('a', DateTime(2026, 12, 1)),
      _w('b', DateTime(2026, 12, 2)),
      _w('c', DateTime(2026, 12, 3)),
      // A day off, then three more: the longest run is three, not six.
      _w('d', DateTime(2026, 12, 5)),
      _w('e', DateTime(2026, 12, 6)),
      _w('f', DateTime(2026, 12, 7)),
    ];
    final List<Achievement> rows =
        achievementsFor(workouts: workouts, visits: <Visit>[]);
    final Achievement streak = _byId(rows, 'streak-seven');
    expect(streak.unlocked, isFalse);
    expect(streak.progress, 3);
  });

  testWidgets('a locked achievement shows how far along it is', (
    WidgetTester tester,
  ) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String me = (await api.currentMember()).id;
    await api.saveWorkoutResult(me, _w('a', DateTime.now()));
    await _pump(tester, api, me);

    expect(find.byKey(const Key('achievement-first-workout')), findsOneWidget);
    expect(find.byKey(const Key('achievement-date-first-workout')),
        findsOneWidget);
    // Locked: a progress bar, no date.
    expect(find.byKey(const Key('achievement-progress-ten-workouts')),
        findsOneWidget);
    expect(find.byKey(const Key('achievement-date-ten-workouts')), findsNothing);
  });
}
