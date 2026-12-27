// The ad interval is one setting on the platform settings screen, and the same
// value is what the shell counts against.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ad_reveal_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/platform_fee_settings_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _owner = 'member@example.com';

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the owner sets the interval where the rest of the settings are',
      (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_owner);
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: PlatformFeeSettingsScreen(api: api),
      ),
    ));
    await _settle(tester);

    expect(find.text('الإعلان اللي بيفتح لوحده'), findsOneWidget);
    final TextField field =
        tester.widget<TextField>(find.byKey(const Key('ad-interval')));
    expect(field.controller!.text, '${AdRevealStore.defaultInterval}');

    await tester.enterText(find.byKey(const Key('ad-interval')), '4');
    await tester.pump();
    expect(find.textContaining('مرة كل 4 فتحة'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('ad-interval-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ad-interval-save')));
    await _settle(tester);

    expect(find.byKey(const Key('ad-interval-saved')), findsOneWidget);
    // The value the shell reads is the value the screen saved.
    expect(await AdRevealStore().interval(), 4);
  });

  testWidgets('zero is refused and the setting stays as it was', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_owner);
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: PlatformFeeSettingsScreen(api: api),
      ),
    ));
    await _settle(tester);

    await tester.enterText(find.byKey(const Key('ad-interval')), '0');
    await tester.ensureVisible(find.byKey(const Key('ad-interval-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ad-interval-save')));
    await _settle(tester);

    expect(find.textContaining('مش فتحة'), findsOneWidget);
    expect(await AdRevealStore().interval(), AdRevealStore.defaultInterval);
  });
}
