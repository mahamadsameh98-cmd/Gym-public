// The questionnaire is the default way into a goal: six answers, the camera as
// a shortcut, and every computed number saying where it came from.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/goals/goal_engine.dart';
import 'package:gym_reach/data/goals/goal_store.dart';
import 'package:gym_reach/features/progress/goal_questionnaire_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(GoalStore store, {double? bf, DateTime? scan, VoidCallback? camera}) =>
    TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: GoalQuestionnaireScreen(
          store: store,
          startingBodyFatPercent: bf,
          scanDate: scan,
          onOpenCamera: camera,
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('answers in, a target out, and the source is on the screen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MemoryGoalStore store = MemoryGoalStore();

    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('goal-weight')), '73.4');
    await tester.enterText(find.byKey(const Key('goal-height')), '165');
    await tester.enterText(find.byKey(const Key('goal-age')), '25');
    // The sex is a dropdown now: open it and pick the man.
    await tester.tap(find.byKey(const Key('goal-sex')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('راجل').last);
    await tester.pumpAndSettle();
    await tester.pump();
    await tester.tap(find.byKey(const Key('goal-compute')));
    await tester.pumpAndSettle();

    // Mifflin, because no scan: 10 x 73.4 + 6.25 x 165 - 5 x 25 + 5 = 1645.
    final StoredGoal? saved = await store.read();
    expect(saved, isNotNull);
    expect(saved!.result.bmr, 1645);
    expect(saved.version, GoalResult.version);

    // The screen says where the number came from, in his words.
    expect(find.byKey(const Key('goal-source')), findsOneWidget);
    expect(find.textContaining('محسوبة من وزنك'), findsOneWidget);
    expect(find.textContaining('${saved.result.target} سعرة'), findsOneWidget);
  });

  testWidgets('sex is required, and the app says what it is for',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MemoryGoalStore store = MemoryGoalStore();

    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('goal-weight')), '80');
    await tester.enterText(find.byKey(const Key('goal-height')), '175');
    await tester.enterText(find.byKey(const Key('goal-age')), '30');
    await tester.tap(find.byKey(const Key('goal-compute')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('goal-error')), findsOneWidget);
    expect(find.textContaining('مش بنستخدمه في حاجة تانية'), findsOneWidget);
    expect(await store.read(), isNull);
  });

  testWidgets('a scan upgrades the numbers and the source names its date',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MemoryGoalStore store = MemoryGoalStore();

    await tester.pumpWidget(
        _app(store, bf: 26.4, scan: DateTime(2026, 7, 13), camera: () {}));
    await tester.pumpAndSettle();

    // The camera is offered inside, not as the gate.
    expect(find.byKey(const Key('goal-open-camera')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('goal-weight')), '73.4');
    await tester.enterText(find.byKey(const Key('goal-height')), '165');
    await tester.enterText(find.byKey(const Key('goal-age')), '25');
    // The sex is a dropdown now: open it and pick the man.
    await tester.tap(find.byKey(const Key('goal-sex')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('راجل').last);
    await tester.pumpAndSettle();
    await tester.pump();
    await tester.tap(find.byKey(const Key('goal-compute')));
    await tester.pumpAndSettle();

    final StoredGoal? saved = await store.read();
    expect(saved!.result.bmr, 1537); // Katch-McArdle, as the sheet says
    expect(find.textContaining('من قراية 13 يوليو'), findsOneWidget);
  });
}
