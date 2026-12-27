// The order a member meets the nutrition area in.
//
// The intake sheet is the first thing: his name, his age, his conditions. The
// measurements come after it, because a measurement is a number the specialist
// reads against the sheet. Before this, the sheet was the one slot with no tap
// at all and the measurements were open from the start, which put the numbers
// before the questions.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/nutrition/intake_form_screen.dart';
import 'package:gym_reach/features/nutrition/measurements_screen.dart';
import 'package:gym_reach/features/nutrition/nutrition_follow_up_screen.dart';
import 'package:gym_reach/models/nutrition_follow_up.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _screen(MockApiClient api) {
  const AppTokens tokens = NavyTokens();
  return TokensScope(
    tokens: tokens,
    child: MaterialApp(
      theme: buildAppTheme(tokens),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: NutritionFollowUpScreen(api: api),
    ),
  );
}

Future<void> settle(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the sheet opens first, and the measurements wait for it',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.subscribeToNutrition('n-sara');
    await api.openIntake('me');

    await tester.pumpWidget(_screen(api));
    await settle(tester);

    // The sheet is open to him and says so; the measurements say they come
    // after it.
    expect(find.text('الاستمارة'), findsOneWidget);
    expect(find.text('مستنية منك'), findsWidgets);
    expect(find.text('بعد الاستمارة'), findsOneWidget);

    // Tapping the measurements changes nothing: they are not open yet.
    await tester.tap(find.text('القياسات'));
    await settle(tester);
    expect(find.byType(MeasurementsScreen), findsNothing);

    // Tapping the sheet opens it, and it leads with the name and the age.
    await tester.tap(find.text('الاستمارة'));
    await settle(tester);
    expect(find.byType(IntakeFormScreen), findsOneWidget);
    expect(find.text('طارق سليم'), findsWidgets);
    expect(find.text('28 سنة'), findsOneWidget);
  });

  testWidgets('once the sheet is submitted the measurements open',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.subscribeToNutrition('n-sara');
    final IntakeForm opened = await api.openIntake('me');
    await api.submitIntake(
      opened.copyWith(goal: 'تنشيف', activity: 'متوسط', mealsPerDay: 3),
      as: Actor.member,
    );

    await tester.pumpWidget(_screen(api));
    await settle(tester);

    expect(find.text('بعد الاستمارة'), findsNothing);
    await tester.tap(find.text('القياسات'));
    await settle(tester);
    expect(find.byType(MeasurementsScreen), findsOneWidget);
  });
}
