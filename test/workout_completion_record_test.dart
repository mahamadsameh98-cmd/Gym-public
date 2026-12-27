// Finishing a workout writes a record of the day it was finished.
//
// The home flow ended on «خلّصت التمرين» and saved nothing, so a member who
// trained and finished found no trace of it in «تقدّمي». Every path that can
// finish a workout writes this record.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/training/exercise_tracking_screen.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the last set of the home flow writes a dated record',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'محمد');
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // The session the home flow opens: the mock's own, so logSet finds it.
    final Workout today = (await api.trainingFeed()).today;
    expect(today.exercises, isNotEmpty);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: ExerciseTrackingScreen(api: api, workout: today),
      ),
    ));
    await tester.pumpAndSettle();

    final List<WorkoutResult> before =
        await api.workoutHistory((await api.currentMember()).id);
    expect(before, isEmpty);

    for (int i = 0; i < 40; i++) {
      if (find.text('خلصت المجموعة').evaluate().isEmpty) {
        break;
      }
      await tester.tap(find.text('خلصت المجموعة'));
      await tester.pumpAndSettle();
    }
    expect(find.text('خلّصت التمرين'), findsOneWidget);

    final List<WorkoutResult> after =
        await api.workoutHistory((await api.currentMember()).id);
    expect(after, hasLength(1));
    expect(after.single.title, today.title);
    expect(after.single.counts, isTrue);
    final DateTime now = DateTime.now();
    expect(after.single.at.year, now.year);
    expect(after.single.at.month, now.month);
    expect(after.single.at.day, now.day);
    expect(find.textContaining('اتسجل'), findsOneWidget);
  });
}
