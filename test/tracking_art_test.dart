import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/training/exercise_tracking_screen.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the log screen shows the movement and counts seconds',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..grant(Grant.premium);
    final Workout workout = await api.workout('timed-chest');
    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (BuildContext _, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: ExerciseTrackingScreen(api: api, workout: workout),
      ),
    ));
    for (int i = 0; i < 12; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.byKey(const Key('exercise-art')), findsOneWidget);
    expect(find.textContaining('ثانية'), findsWidgets);
    expect(find.textContaining('تكرار'), findsNothing);
  });
}
