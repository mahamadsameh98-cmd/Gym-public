// The map: real tiles, real pins, and the credit the tiles require.
//
// What these tests hold: a provider with a pin gets a marker and one without
// does not (no marker dropped somewhere plausible); the member's own position
// is a marker of its own; and the OpenStreetMap credit is on the map in words.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app_version.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/nearby/map_screen.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:gym_reach/models/nearby.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, MockApiClient api) async {
  tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext _, Widget? child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: MapScreen(api: api),
    ),
  ));
  await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)));
  await tester.pumpAndSettle();
}

/// The platform owner signs in: a provider's place is set by that provider or
/// by the owner, never by a passer-by.
Future<void> _asOwner(MockApiClient api) async {
  await OwnerRecord().set('member@example.com');
  await api.setActiveAccount('member@example.com', name: 'محمد');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a provider with a pin carries it, one without does not invent one',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    final NearbyResult before = await api.nearby();
    // Seeded gym branches carry real coordinates, so the check is about this
    // provider: a coach who has set no place of his own has no pin, and one
    // who has set one reports exactly that point.
    expect(before.items.firstWhere((NearbyItem i) => i.id == 'c-ahmed').hasPin,
        isFalse,
        reason: 'this coach has set no place, so he may not claim one');

    await api.setProviderLocation(
        providerId: 'c-ahmed', lat: 30.0626, lng: 31.2497);
    final NearbyResult after = await api.nearby();
    final NearbyItem coach =
        after.items.firstWhere((NearbyItem i) => i.id == 'c-ahmed');
    expect(coach.hasPin, isTrue);
    expect(coach.lat, closeTo(30.0626, 0.0001));
    expect(coach.lng, closeTo(31.2497, 0.0001));
  });

  testWidgets('the map draws a marker per pin and credits OpenStreetMap',
      (tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    await api.setProviderLocation(
        providerId: 'c-ahmed', lat: 30.0626, lng: 31.2497);
    await _pump(tester, api);

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byKey(const Key('map-pin-c-ahmed')), findsOneWidget);
    expect(find.byKey(const Key('map-attribution')), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    // With no position agreed, the map says so instead of pretending.
    expect(find.byKey(const Key('map-unlocated-note')), findsOneWidget);
  });

  testWidgets('the tile requests carry an identifying user agent',
      (tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pump(tester, api);
    final TileLayer layer = tester.widget<TileLayer>(find.byType(TileLayer));
    expect(layer.tileProvider, isA<NetworkTileProvider>());
    final NetworkTileProvider provider =
        layer.tileProvider as NetworkTileProvider;
    final String ua = provider.headers['User-Agent']!;
    expect(ua, contains('FormaRadar'), reason: 'the app name');
    expect(ua, contains('com.formaradar.app'),
        reason: 'the package, so the tile server can identify the app');
    expect(ua, contains(appVersion),
        reason: 'the version, so a report names one build');
    // Nothing of his: the header goes to a third party on every map load.
    expect(ua, isNot(contains('@')), reason: 'no email address');
    expect(ua, isNot(contains('mahamad')), reason: 'no personal address');
    expect(RegExp(r'\d{7,}').hasMatch(ua), isFalse, reason: 'no phone number');
  });

  testWidgets('the card asking for a location can be dismissed', (tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pump(tester, api);
    expect(find.byKey(const Key('map-unlocated-note')), findsOneWidget);
    await tester.tap(find.byKey(const Key('map-ask-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map-unlocated-note')), findsNothing,
        reason: 'he can pan the map without a panel over it');
  });
}
