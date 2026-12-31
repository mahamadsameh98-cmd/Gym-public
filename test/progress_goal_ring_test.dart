// The progress screen, in the order the owner approved: the goal first, with
// the ring carrying how far along it he is, and nothing invented when a number
// is missing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/goals/goal_engine.dart';
import 'package:gym_reach/data/goals/goal_store.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/progress/progress_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

StoredGoal _goal({
  required GoalKind kind,
  required double from,
  required double to,
}) {
  final GoalInputs inputs = GoalInputs(
    weightKg: from,
    heightCm: 175,
    age: 28,
    sex: GoalSex.male,
    activity: GoalActivity.moderate,
    goal: kind,
    targetKg: to,
  );
  return StoredGoal(
    inputs: inputs,
    result: computeGoal(inputs),
    source: 'إجاباتك',
    version: 'v1',
    computedAt: DateTime.now(),
  );
}

InBodyReading _reading({
  required String id,
  required String memberId,
  required double weight,
  double? fat,
  double? muscle,
}) {
  return InBodyReading(
    id: id,
    memberId: memberId,
    at: DateTime.now().subtract(Duration(days: id == 'a' ? 30 : 3)),
    values: <InBodyField, InBodyValue>{
      InBodyField.weight: InBodyValue(value: weight, raw: '$weight', confidence: 0.9),
      if (fat != null)
        InBodyField.bodyFatPercent: InBodyValue(value: fat, raw: '$fat', confidence: 0.8),
      if (muscle != null)
        InBodyField.skeletalMuscle: InBodyValue(value: muscle, raw: '$muscle', confidence: 0.8),
    },
  );
}

Widget _app(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('no goal asks for one, and shows no invented ring',
      (WidgetTester tester) async {
    final ApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(ProgressScreen(
      api: api,
      goalStore: MemoryGoalStore(),
      inBodyStore: MemoryInBodyStore(),
    )));
    await tester.pumpAndSettle();
    expect(find.text('لسه محددتش هدفك'), findsOneWidget);
    expect(find.text('حدد هدفك'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a losing goal shows the distance covered and what is left',
      (WidgetTester tester) async {
    final ApiClient api = MockApiClient(latency: Duration.zero);
    final MemoryGoalStore goals = MemoryGoalStore();
    await goals.write(_goal(kind: GoalKind.lose, from: 86.2, to: 80.2));
    final String memberId = (await api.currentMember()).id;
    final MemoryInBodyStore scans = MemoryInBodyStore();
    await scans.add(_reading(
        id: 'a', memberId: memberId, weight: 86.2, fat: 24.6, muscle: 33.5));
    await scans.add(_reading(
        id: 'b', memberId: memberId, weight: 82.4, fat: 22.1, muscle: 34.1));

    await tester.pumpWidget(_app(ProgressScreen(
      api: api,
      goalStore: goals,
      inBodyStore: scans,
    )));
    await tester.pumpAndSettle();

    expect(find.textContaining('هدفك: خسارة دهون'), findsOneWidget);
    // 3.8 of 6.0 covered, 2.2 left.
    expect(find.text('3.8 / 6.0'), findsOneWidget);
    expect(find.textContaining('فاضل 2.2'), findsOneWidget);
  });

  testWidgets('a gaining goal uses the same arithmetic in the other direction',
      (WidgetTester tester) async {
    final ApiClient api = MockApiClient(latency: Duration.zero);
    final MemoryGoalStore goals = MemoryGoalStore();
    await goals.write(_goal(kind: GoalKind.build, from: 78.0, to: 81.0));
    final String memberId = (await api.currentMember()).id;
    final MemoryInBodyStore scans = MemoryInBodyStore();
    await scans.add(_reading(id: 'a', memberId: memberId, weight: 78.0, muscle: 33.0));
    await scans.add(_reading(id: 'b', memberId: memberId, weight: 79.2, muscle: 34.1));

    await tester.pumpWidget(_app(ProgressScreen(
      api: api,
      goalStore: goals,
      inBodyStore: scans,
    )));
    await tester.pumpAndSettle();

    expect(find.textContaining('هدفك: بناء عضل'), findsOneWidget);
    expect(find.text('1.2 / 3.0'), findsOneWidget);
    expect(find.textContaining('فاضل 1.8'), findsOneWidget);
  });

  testWidgets('no scans says so instead of showing zeros',
      (WidgetTester tester) async {
    final ApiClient api = MockApiClient(latency: Duration.zero);
    final MemoryGoalStore goals = MemoryGoalStore();
    await goals.write(_goal(kind: GoalKind.lose, from: 86.2, to: 80.2));

    await tester.pumpWidget(_app(ProgressScreen(
      api: api,
      goalStore: goals,
      inBodyStore: MemoryInBodyStore(),
    )));
    await tester.pumpAndSettle();

    // The screen grew a rest timer under the ring, so this line is below the
    // fold on a test-sized screen. Scroll to it: the fact under test is what
    // the screen says with no scans, not where it sits.
    await tester.scrollUntilVisible(
      find.textContaining('لسه مفيش قياس إن بودي محفوظ'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('لسه مفيش قياس إن بودي محفوظ'), findsOneWidget);
    expect(find.text('0.0'), findsNothing);
  });
}
