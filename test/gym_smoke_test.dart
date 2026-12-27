import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  for (final AppTokens t in <AppTokens>[const NavyTokens(), const IvoryTokens()]) {
    testWidgets('gym profile renders ${t.runtimeType}', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final MockApiClient api = MockApiClient(latency: Duration.zero);
      await tester.pumpWidget(TokensScope(
        tokens: t,
        child: MaterialApp(theme: buildAppTheme(t), home: GymProfileScreen(api: api, gymId: 'iron-house')),
      ));
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(tester.takeException(), isNull);
      expect(find.text('أيرون هاوس'), findsWidgets);
    });
  }
}
