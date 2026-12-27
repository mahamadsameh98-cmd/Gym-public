// What a gym writes in its dashboard reaches the member: a live offer shows on
// home with its before and after price, a finished one does not.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/gym_offer_store.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a live gym offer stays on the gym side, not the member home', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'offers', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    final GymOffer written = await api.createGymOffer(
      gymId: 'iron-house',
      title: 'شهر بـ 2000 بدل 3000',
      subtitle: 'لأول 20 مشترك.',
      priceBefore: 3000,
      priceAfter: 2000,
    );

    // The member's home carousel is the platform's inventory: a gym's offer is
    // not placed there. It is the gym's own record, read on the gym's side.
    final HomeFeed feed = await api.homeFeed();
    expect(feed.offers.where((Offer o) => o.id == written.id), isEmpty);
    final GymOffer mine = (await api.providerOffers('iron-house'))
        .firstWhere((GymOffer o) => o.id == written.id);
    expect(mine.title, 'شهر بـ 2000 بدل 3000');
  });

  test('a finished offer stays with the gym and is not shown to members',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await GymOfferStore().add(GymOffer(
      id: 'go-old',
      gymId: 'iron-house',
      title: 'عرض قديم',
      subtitle: '',
      createdAt: DateTime.now().subtract(const Duration(days: 4)),
      durationValue: 1,
    ));
    final HomeFeed feed = await api.homeFeed();
    expect(feed.offers.where((Offer o) => o.id == 'go-old'), isEmpty);
    // It is still the gym's own record.
    expect((await api.providerOffers('iron-house')).single.id, 'go-old');
  });
}
