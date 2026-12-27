import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/training/workout_history_screen.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a session remembers the workout it came from, and an old one does not',
      () {
    final WorkoutResult fresh = WorkoutResult.fromJson(<String, dynamic>{
      'id': 's1',
      'title': 'تمرين',
      'at': DateTime.now().toIso8601String(),
      'done': <String>['a'],
      'skipped': <String>[],
      'total': 1,
      'finished': true,
      'workoutId': 'w-1',
    });
    expect(fresh.repeatable, isTrue);
    expect(fresh.toJson()['workoutId'], 'w-1');

    final WorkoutResult old = WorkoutResult.fromJson(<String, dynamic>{
      'id': 's2',
      'title': 'تمرين',
      'at': DateTime.now().toIso8601String(),
      'done': <String>['a'],
      'skipped': <String>[],
      'total': 1,
      'finished': true,
    });
    expect(old.repeatable, isFalse);
  });

  testWidgets('only a session with a workout behind it offers a repeat',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String me = (await api.currentMember()).id;
    final DateTime now = DateTime.now();
    await api.saveWorkoutResult(
      me,
      WorkoutResult(
        id: 's-with',
        title: 'تمرين الصدر',
        at: now.subtract(const Duration(days: 2)),
        done: const <String>['ضغط'],
        skipped: const <String>[],
        total: 1,
        finished: true,
        workoutId: 'w-1',
      ),
    );
    await api.saveWorkoutResult(
      me,
      WorkoutResult(
        id: 's-without',
        title: 'تمرين قديم',
        at: now.subtract(const Duration(days: 5)),
        done: const <String>['سكوات'],
        skipped: const <String>[],
        total: 1,
        finished: true,
      ),
    );
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: WorkoutHistoryScreen(api: api),
      ),
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('كرّر التمرين'), findsOneWidget);
  });
}
