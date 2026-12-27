// Item 19: distance and rating in one rule, the member's area stored rather
// than a track, and no permission means the ordinary order rather than an
// empty screen.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/nearby/nearby_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/data/location/device_location.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/nearby.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  _screens();
  _deviceFix();
  _providerDeviceLocation();
  _providerPins();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the rule weighs distance and rating together', () {
    const NearbyItem near = NearbyItem(
        id: 'a', name: 'قريب', kind: NearbyKind.gym, rating: 4.0, distanceKm: 1);
    const NearbyItem farButLoved = NearbyItem(
        id: 'b', name: 'بعيد', kind: NearbyKind.gym, rating: 4.9, distanceKm: 2);
    const NearbyItem nextDoor = NearbyItem(
        id: 'c', name: 'جنبي', kind: NearbyKind.gym, rating: 3.0, distanceKm: 0.2);

    // 1 - 1.5*4.0 = -5 ; 2 - 1.5*4.9 = -5.35 ; 0.2 - 1.5*3 = -4.3
    expect(NearbyRanking.score(farButLoved), lessThan(NearbyRanking.score(near)));
    expect(NearbyRanking.score(near), lessThan(NearbyRanking.score(nextDoor)));
    final List<NearbyItem> ordered =
        NearbyRanking.order(<NearbyItem>[nextDoor, near, farButLoved]);
    expect(ordered.map((NearbyItem i) => i.id).toList(), <String>['b', 'a', 'c']);
    // The weight is a named setting, and the two inputs are both in the score.
    expect(NearbyRanking.ratingWeightKm, greaterThan(0));
  });

  test('a place with no location keeps its place instead of being guessed',
      () {
    const NearbyItem noPlace = NearbyItem(
        id: 'x', name: 'بدون مكان', kind: NearbyKind.coach, rating: 4.9);
    const NearbyItem placed = NearbyItem(
        id: 'y', name: 'معروف', kind: NearbyKind.gym, rating: 3.0, distanceKm: 9);
    final List<NearbyItem> ordered =
        NearbyRanking.order(<NearbyItem>[noPlace, placed]);
    expect(ordered.first.id, 'y');
    expect(ordered.last.id, 'x');
  });

  test('no permission means the ordinary order, not an empty list', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
    );

    final NearbyResult before = await api.nearby();
    expect(before.ranked, isFalse);
    expect(before.items, isNotEmpty);
    expect(before.items.first.kind, NearbyKind.gym);

    await api.setLocationConsent(
        granted: true, city: 'القاهرة', area: 'المعادي');
    final NearbyResult after = await api.nearby();
    expect(after.ranked, isTrue);
    expect(after.area, 'المعادي');
    expect(after.items.length, before.items.length);
    // Ranked, the order is the rule's, not the app's.
    expect(after.items.first.distanceKm, isNotNull);
  });

  test('the stored consent keeps the area and nothing else', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
    );
    await api.setLocationConsent(
        granted: true, city: 'القاهرة', area: 'مدينة نصر');
    final LocationConsent stored = await api.locationConsent();
    expect(stored.granted, isTrue);
    expect(stored.area, 'مدينة نصر');
    // Declining is a real answer and replaces it.
    await api.setLocationConsent(granted: false, city: '', area: '');
    expect((await api.locationConsent()).granted, isFalse);
    expect((await api.nearby()).ranked, isFalse);
  });
}

// The screens: both states of the nearby list.
void _screens() {
  Future<void> pumpNearby(WidgetTester tester, MockApiClient api) async {
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: NearbyScreen(api: api),
      ),
    ));
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      tester.takeException();
    }
  }

  testWidgets('without permission the list still shows, in the ordinary order',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await pumpNearby(tester, api);
    expect(find.byKey(const Key('nearby-unranked-note')), findsOneWidget);
    expect(find.byKey(const Key('nearby-enable')), findsOneWidget);
    expect(find.text('أيرون هاوس'), findsOneWidget);
    expect(find.byKey(const Key('nearby-distance-iron-house')), findsNothing);
  });

  testWidgets('with permission the list is ranked and carries the distances',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
    );
    await api.setLocationConsent(
        granted: true, city: 'القاهرة', area: 'المعادي');
    await pumpNearby(tester, api);
    expect(find.byKey(const Key('nearby-unranked-note')), findsNothing);
    expect(find.byKey(const Key('nearby-distance-iron-house')), findsOneWidget);
  });
}

// A coach's own pin is what ranks a coach, and a gym is measured from the
// nearest branch that has one.
void _providerPins() {
  test('a coach with a pin is ranked; without one it keeps its place', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
    );
    await api.setLocationConsent(
        granted: true, city: 'القاهرة', area: 'المعادي');

    final NearbyResult before = await api.nearby();
    final NearbyItem coachBefore =
        before.items.firstWhere((NearbyItem i) => i.kind == NearbyKind.coach);
    expect(coachBefore.distanceKm, isNull);

    // The coach sets its own location.
    final String coachId = coachBefore.id;
    await api.setActiveAccount('ahmed.shaban@gymreach.test');
    await api.setProviderLocation(
        providerId: coachId, lat: 30.0620, lng: 31.2200);

    final NearbyResult after = await api.nearby();
    final NearbyItem coachAfter =
        after.items.firstWhere((NearbyItem i) => i.id == coachId);
    expect(coachAfter.distanceKm, isNotNull);
    expect(coachAfter.distanceKm! < 1, isTrue);
  });

  test('a provider cannot set another provider\'s location', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('ahmed.shaban@gymreach.test');
    await expectLater(
      api.setProviderLocation(providerId: 'p-sara', lat: 30, lng: 31),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      api.setProviderLocation(providerId: 'p-ahmed', lat: 200, lng: 31),
      throwsA(isA<ArgumentError>()),
    );
  });
}

// The position comes from the device, once, at the moment he agrees.
void _deviceFix() {
  test('agreeing stores the fix the device returns', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0620, 31.2200),
    );
    final LocationConsent consent = await api.setLocationConsent(
        granted: true, city: 'القاهرة', area: 'المعادي');
    expect(consent.granted, isTrue);
    expect(consent.lat, closeTo(30.0620, 0.0001));
    expect(consent.lng, closeTo(31.2200, 0.0001));
    final NearbyResult result = await api.nearby();
    expect(result.ranked, isTrue);
  });

  test('a refused permission keeps the area and ranks nothing', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // No device fix available, which is what a refusal looks like here.
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final LocationConsent consent = await api.setLocationConsent(
        granted: true, city: 'القاهرة', area: 'المعادي');
    expect(consent.granted, isFalse, reason: 'no fix means no ranking');
    expect(consent.area, 'المعادي');
    expect(consent.lat, isNull);
    final NearbyResult result = await api.nearby();
    expect(result.ranked, isFalse);
    expect(result.items, isNotEmpty);
  });
}

// The provider's own location comes from the device, and a failure keeps the
// old one. No screen asks for a coordinate.
void _providerDeviceLocation() {
  test('the button stores the fix the device returns', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0700, 31.2300),
    );
    await api.setActiveAccount('ahmed.shaban@gymreach.test');
    final ({double lat, double lng})? fix =
        await api.setProviderLocationFromDevice('p-ahmed');
    expect(fix, isNotNull);
    final ({double lat, double lng})? stored =
        await api.providerLocation('p-ahmed');
    expect(stored!.lat, closeTo(30.0700, 0.0001));
  });

  test('no fix keeps the previous location and stores nothing', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('ahmed.shaban@gymreach.test');
    // A location already on record, from an earlier successful read.
    await api.setProviderLocation(providerId: 'p-ahmed', lat: 30.05, lng: 31.25);

    final ({double lat, double lng})? fix =
        await api.setProviderLocationFromDevice('p-ahmed');
    expect(fix, isNull);
    final ({double lat, double lng})? stored =
        await api.providerLocation('p-ahmed');
    expect(stored!.lat, closeTo(30.05, 0.0001), reason: 'the old one stays');
    expect(stored.lng, closeTo(31.25, 0.0001));
  });
}
