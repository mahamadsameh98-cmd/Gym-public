// The provider's photo is its own switch: closed means no control and an honest
// line, open means it can set and replace it, kept on the device.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  test('the photo is refused while the owner keeps it closed', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await expectLater(
      api.setProviderPhoto('iron-house', Uint8List.fromList(<int>[1, 2, 3])),
      throwsA(isA<Exception>()),
    );
    expect(await api.providerPhoto('iron-house'), isNull);
  });

  test('with the switch on the provider sets and replaces its own photo',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'photo', enabled: true);
    final Uint8List first = Uint8List.fromList(<int>[9, 9, 9]);
    await api.setProviderPhoto('iron-house', first);
    expect(await api.providerPhoto('iron-house'), first);
    final Uint8List second = Uint8List.fromList(<int>[7, 7]);
    await api.setProviderPhoto('iron-house', second);
    expect(await api.providerPhoto('iron-house'), second);
    await api.setProviderPhoto('iron-house', null);
    expect(await api.providerPhoto('iron-house'), isNull);
  });

  testWidgets('the dashboard offers the photo only while it is open',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    tester.view.physicalSize = const Size(430, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);
    expect(find.byKey(const Key('provider-photo-change')), findsNothing);
    expect(find.textContaining('ما اتفتحتش صورة البروفايل'), findsOneWidget);

    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'photo', enabled: true);
    await tester
        .pumpWidget(_app(GymDashboardScreen(key: UniqueKey(), api: api)));
    await _settle(tester);
    expect(find.byKey(const Key('provider-photo-change')), findsOneWidget);
  });

  testWidgets('a coach and a nutrition specialist carry the same photo control',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    tester.view.physicalSize = const Size(430, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Closed first: the coach sees why, and no control.
    await tester.pumpWidget(
        _app(ProviderDashboardScreen(api: api, providerId: 'c-ahmed')));
    await _settle(tester);
    expect(find.byKey(const Key('provider-photo-change')), findsNothing);

    await api.setProviderGrant(
        providerId: 'p-ahmed', grant: 'photo', enabled: true);
    await tester.pumpWidget(_app(ProviderDashboardScreen(
        key: UniqueKey(), api: api, providerId: 'c-ahmed')));
    await _settle(tester);
    expect(find.byKey(const Key('provider-photo-change')), findsOneWidget);

    // And the nutritionist gets the same control from its own switch.
    await api.setProviderGrant(
        providerId: 'p-sara', grant: 'photo', enabled: true);
    await tester.pumpWidget(_app(ProviderDashboardScreen(
        key: UniqueKey(), api: api, providerId: 'n-sara')));
    await _settle(tester);
    expect(find.byKey(const Key('provider-photo-change')), findsOneWidget);
  });
}
