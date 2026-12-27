// The nutritionists list: promoted above the stars, and the stars order the
// rest. A paid position moves a card; it never touches a rating.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/coaches/coaches_screen.dart';
import 'package:gym_reach/models/coach.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the promoted nutritionist is first and says why',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: CoachesScreen(api: api, startAt: CoachSpecialty.nutritionist),
      ),
    ));
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      tester.takeException();
    }

    // The list is the nutritionists, not the coaches: the demo record's
    // nutritionist is on it. The screen's title covers both rooms, so the
    // proof that this is the nutrition side is who is listed, not a heading.
    expect(find.text('سارة منير'), findsWidgets);
    expect(find.text('مميز'), findsOneWidget);

    // The promoted card is above the higher-rated one.
    final double promotedY = tester.getTopLeft(find.text('عمر لطفي')).dy;
    final double topRatedY = tester.getTopLeft(find.text('سارة منير')).dy;
    expect(promotedY, lessThan(topRatedY));
  });
}
