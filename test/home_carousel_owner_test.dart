// The member's home carousel is the platform's inventory.
//
// A gym, a coach or a supplement company places its own ads on its own page,
// never on the member's home. This pins the rule where the feed is built.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('every card on the home carousel is the platform own', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('mohamed@gymreach.app', name: 'محمد');
    final HomeFeed feed = await api.homeFeed();
    expect(feed.offers, isNotEmpty);
    for (final Offer o in feed.offers) {
      expect(o.owner, OfferOwner.platform, reason: o.title);
    }
  });

  test('a gym writes an offer and it does not reach the home carousel',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('iron.house@gymreach.test');
    await api.createGymOffer(
      gymId: 'p-iron',
      title: 'عرض الجيم',
      subtitle: 'شهر بنص السعر',
    );
    final HomeFeed feed = await api.homeFeed();
    expect(feed.offers.any((Offer o) => o.title == 'عرض الجيم'), isFalse);
  });
}
