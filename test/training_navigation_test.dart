import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/coaches/coaches_screen.dart';
import 'package:gym_reach/features/training/workout_categories_screen.dart';
import 'package:gym_reach/features/training/exercise_library_screen.dart';
import 'package:gym_reach/features/training/workout_detail_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('every door on the training screen leads somewhere honest',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = MockApiClient(latency: Duration.zero)..grant(Grant.premium);
    const tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (_, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: WorkoutCategoriesScreen(api: api),
      ),
    ));
    await tester.pumpAndSettle();
    final NavigatorState navigator =
        tester.state<NavigatorState>(find.byType(Navigator));

    // The training screen is the member's plan and today's session. The four
    // category chips it used to open are gone by design, so this walks the
    // doors that are actually on it and checks each one lands on a real screen.
    await tester.ensureVisible(find.text('ابدأ التمرين'));
    await tester.tap(find.text('ابدأ التمرين'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutDetailScreen), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('مكتبة التمارين'));
    await tester.tap(find.text('مكتبة التمارين'));
    // The library loads the whole exercise set, so it does not settle: bounded
    // pumps are enough to prove the screen is the one that opened.
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(ExerciseLibraryScreen), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('المدربين'));
    await tester.tap(find.text('المدربين'));
    await tester.pumpAndSettle();
    expect(find.byType(CoachesScreen), findsOneWidget);
  });
}
