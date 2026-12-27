// The owner's promotion switch is the only thing that decides the home
// carousel: unpromoting a provider takes his banner off, and promoting one puts
// his banner on, pointing at his real page.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('unpromoting a provider removes his banner from the home carousel',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    HomeFeed before = await api.homeFeed();
    expect(before.banners.any((PromoBanner b) => b.ownerId == 'iron-house'),
        isTrue);

    await api.setPromoted(entryId: 'p-iron', promoted: false);

    final HomeFeed after = await api.homeFeed();
    expect(after.banners.any((PromoBanner b) => b.ownerId == 'iron-house'),
        isFalse, reason: 'the switch must move the carousel');
    // The other promoted provider is untouched.
    expect(after.banners.any((PromoBanner b) => b.ownerId == 'n-sara'), isTrue);
  });

  test('promoting a provider puts his banner on, pointing at his own page',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setPromoted(entryId: 'p-ahmed', promoted: true);

    final HomeFeed feed = await api.homeFeed();
    final PromoBanner ahmed =
        feed.banners.firstWhere((PromoBanner b) => b.ownerId == 'c-ahmed');
    // The destination is the coach's real id, not the admin row id.
    expect(ahmed.owner, OfferOwner.coach);
    expect(ahmed.ownerId, 'c-ahmed');
  });
}
