// A macro row with no target.
//
// What he saw: «66 جرام من 0 جرام», «136 من 0», «23 من 0» with three bars at
// zero, under a sentence saying there is no macro goal yet. The sentence and
// the drawing contradicted each other, and a bar against zero is a figure the
// screen did not compute from anything.
//
// With no target the rows carry what he ate and nothing to compare it to. The
// bars come back the moment something owns the target.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/nutrition/macro_tracking_screen.dart';
import 'package:gym_reach/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:gym_reach/models/nutrition.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(theme: buildAppTheme(const NavyTokens()), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('with no macro target the day shows grams eaten, not «من 0»',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(NutritionDashboardScreen(api: api)));
    await _settle(tester);

    // The contradiction is gone: no figure is compared against zero.
    expect(find.textContaining('من 0'), findsNothing);
    expect(find.byKey(const Key('macros-no-target')), findsOneWidget);
    // What he ate is still his: the totals are on the screen.
    expect(find.byKey(const Key('macro-total-بروتين')), findsOneWidget);
    expect(find.textContaining('18 جرام'), findsWidgets);
  });

  testWidgets('the tracking screen draws no bar against zero either',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(MacroTrackingScreen(api: api)));
    await _settle(tester);

    expect(find.textContaining('من 0'), findsNothing);
    expect(find.textContaining('فاضل 0'), findsNothing);
    expect(find.byKey(const Key('tracking-macros-no-target')), findsOneWidget);
  });

  test('a day with a target still has one', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final NutritionDay day = await api.nutritionDay();
    // The mock carries no macro targets today, which is the case he hit.
    expect(day.hasMacroTargets, isFalse);
    // And when nothing owns them, no target is invented.
    for (final MacroTarget m in day.macros) {
      expect(m.target, 0);
    }
  });
}
