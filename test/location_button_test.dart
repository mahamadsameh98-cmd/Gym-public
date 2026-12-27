// One button, one rule, for all three accounts: the gym, the coach and the
// member set their own location from the device. No coordinate is typed
// anywhere, and a refused or empty fix keeps the old location and says so.
//
// The bug this guards: the provider's location card was nested inside the
// nutrition-only branch of the dashboard, so a gym or a coach could not reach
// it at all, and a brand-new account had no members list to hang it on.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/location/device_location.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
import 'package:gym_reach/features/nearby/nearby_screen.dart';
import 'package:gym_reach/models/nearby.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _harness(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

/// The card sits below the fold, so bring it up before touching it.
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.dragUntilVisible(
    target,
    find.byType(ListView).first,
    const Offset(0, -220),
  );
  await tester.pump();
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the gym and the coach both reach the location button',
      (WidgetTester tester) async {
    for (final String id in <String>['p-iron', 'c-ahmed']) {
      final MockApiClient api = MockApiClient(
        latency: Duration.zero,
        deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
      );
      await tester.pumpWidget(_harness(
        ProviderDashboardScreen(api: api, providerId: id),
      ));
      await _settle(tester);
      await _scrollTo(tester,
          find.byKey(const Key('provider-location-use-device')));
      expect(find.text('مكانك على الخريطة'), findsWidgets,
          reason: 'the card is on screen for $id');
      expect(find.byKey(const Key('provider-location-use-device')),
          findsOneWidget);
      expect(find.byKey(const Key('provider-location-state')), findsOneWidget);
    }
  });

  testWidgets('the provider button stores the device fix, never a typed one',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
    );
    // The gym is signed in to its own account, as it would be on its phone.
    await api.setActiveAccount('iron.house@gymreach.test');
    expect(await api.providerLocation('p-iron'), isNull);

    await tester.pumpWidget(_harness(
      ProviderDashboardScreen(api: api, providerId: 'p-iron'),
    ));
    await _settle(tester);
    await _scrollTo(tester,
        find.byKey(const Key('provider-location-use-device')));
    await tester.tap(find.byKey(const Key('provider-location-use-device')));
    await _settle(tester);

    final ({double lat, double lng})? pin =
        await api.providerLocation('p-iron');
    expect(pin, isNotNull);
    expect(pin!.lat, closeTo(30.0606, 0.0001));
    expect(find.byKey(const Key('provider-location-saved')), findsOneWidget);
  });

  testWidgets('no fix keeps the provider location and says so',
      (WidgetTester tester) async {
    // No device fix at all: the service is off or the answer was no.
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // The gym sets its own place first, then the device gives nothing.
    await api.setActiveAccount('iron.house@gymreach.test');
    await api.setProviderLocation(
        providerId: 'p-iron', lat: 30.01, lng: 31.02);

    await tester.pumpWidget(_harness(
      ProviderDashboardScreen(api: api, providerId: 'p-iron'),
    ));
    await _settle(tester);
    await _scrollTo(tester,
        find.byKey(const Key('provider-location-use-device')));
    await tester.tap(find.byKey(const Key('provider-location-use-device')));
    await _settle(tester);

    final ({double lat, double lng})? pin =
        await api.providerLocation('p-iron');
    expect(pin!.lat, closeTo(30.01, 0.0001));
    expect(find.byKey(const Key('provider-location-error')), findsOneWidget);
  });

  testWidgets('the member button stores one fix and ranks the list',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
    );
    await api.setLocationConsent(granted: false, city: 'القاهرة', area: 'المعادي');
    expect((await api.nearby()).ranked, isFalse);

    await tester.pumpWidget(_harness(NearbyScreen(api: api)));
    await _settle(tester);
    expect(find.byKey(const Key('nearby-unranked-note')), findsOneWidget);
    expect(find.text('استخدم موقعي الحالي'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nearby-enable')));
    await _settle(tester);

    final ({double lat, double lng})? point =
        await api.setMemberLocationFromDevice();
    expect(point, isNotNull);
    expect((await api.nearby()).ranked, isTrue);
    expect(find.byKey(const Key('nearby-unranked-note')), findsNothing);
  });

  testWidgets('the member with no fix stays unranked and is told why',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setLocationConsent(granted: false, city: 'القاهرة', area: 'المعادي');

    await tester.pumpWidget(_harness(NearbyScreen(api: api)));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('nearby-enable')));
    await _settle(tester);

    expect(find.byKey(const Key('nearby-location-error')), findsOneWidget);
    expect(find.byKey(const Key('nearby-unranked-note')), findsOneWidget);
    final LocationConsent stored = await api.locationConsent();
    expect(stored.granted, isFalse);
    expect(stored.area, 'المعادي');
  });
}
