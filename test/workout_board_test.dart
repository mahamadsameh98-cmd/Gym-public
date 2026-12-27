// The board groups the sessions by the day they were finished, newest first,
// and marks the days he actually finished one.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/training/workout_history_screen.dart';
import 'package:gym_reach/models/member.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

WorkoutResult _result(String id, DateTime at, {bool finished = true}) =>
    WorkoutResult(
      id: id,
      title: 'تمرين $id',
      at: at,
      done: <String>['e1'],
      skipped: <String>[],
      total: 3,
      finished: finished,
    );

void main() {
  testWidgets('one block per day, the finished day marked',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'محمد');
    final Member m = await api.currentMember();
    final DateTime now = DateTime.now();
    await api.saveWorkoutResult(m.id, _result('a', now));
    await api.saveWorkoutResult(
        m.id, _result('b', now.subtract(const Duration(days: 1))));

    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: WorkoutHistoryScreen(api: api),
      ),
    ));
    await tester.pumpAndSettle();

    // Two days, two blocks, and the day he finished one carries its mark.
    final String todayKey =
        'board-day-${now.year}-${now.month}-${now.day}';
    expect(find.byKey(Key(todayKey)), findsOneWidget);
    expect(find.byKey(Key('board-day-done-${now.year}-${now.month}-${now.day}')),
        findsOneWidget);
    expect(find.text('خلصت تمرين'), findsNWidgets(2));
    expect(find.text('تمرين a'), findsOneWidget);
    expect(find.text('تمرين b'), findsOneWidget);
  });
}
