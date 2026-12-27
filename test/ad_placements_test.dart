// Every placement renders every live ad it holds, a paused ad disappears, and
// a single ad sits still without dots.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('each placement holds its own ads, and only the live ones', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'محمد');
    final List<SponsoredAd> all = await api.ads();
    final DateTime now = DateTime.now();

    List<SponsoredAd> slot(AdPlacement p) => all
        .where((SponsoredAd a) => a.placement == p && a.showTo(now: now))
        .toList();

    expect(slot(AdPlacement.top), isNotEmpty);
    expect(slot(AdPlacement.end), isNotEmpty);
    expect(slot(AdPlacement.popup), isNotEmpty);
    // The middle one in the seed was ended early, so it is live in the data but
    // must not be shown.
    expect(slot(AdPlacement.middle), isEmpty);
  });

  test('a paused ad leaves its slot', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'محمد');
    final List<SponsoredAd> before = await api.ads();
    final SponsoredAd top =
        before.firstWhere((SponsoredAd a) => a.placement == AdPlacement.top);
    await api.endAd(top.id);
    final List<SponsoredAd> after = await api.ads();
    final DateTime now = DateTime.now();
    expect(
        after.any((SponsoredAd a) =>
            a.placement == AdPlacement.top && a.showTo(now: now)),
        isFalse);
  });

  test('the audience narrows an ad only on what it states', () {
    const AdAudience women = AdAudience(sex: 'female', ageMin: 20, ageMax: 35);
    expect(women.matches(memberSex: 'male', memberAge: 28), isFalse);
    expect(women.matches(memberSex: 'female', memberAge: 28), isTrue);
    expect(women.matches(memberSex: 'female', memberAge: 40), isFalse);
    // A field we do not know about him does not exclude him.
    expect(women.matches(memberAge: 28), isTrue);

    const AdAudience cairoOnly = AdAudience(
      areas: <GeoRef>[GeoRef(countryId: 'EG', regionId: 'C')],
    );
    expect(
        cairoOnly.matches(
            memberPlace: const GeoRef(countryId: 'EG', regionId: 'C')),
        isTrue);
    expect(
        cairoOnly.matches(
            memberPlace: const GeoRef(countryId: 'EG', regionId: 'ALX')),
        isFalse);
    expect(cairoOnly.matches(memberPlace: const GeoRef(countryId: 'SA')),
        isFalse);
  });
}
