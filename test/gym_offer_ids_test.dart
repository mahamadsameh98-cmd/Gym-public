import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('two offers written back to back get different ids', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'duration', enabled: true);
    final GymOffer a = await api.createProviderOffer(
      providerId: 'iron-house',
      title: 'الأول',
      subtitle: '',
      priceBefore: 2000,
      priceAfter: 1500,
      durationValue: 7,
      durationUnit: OfferDurationUnit.days,
    );
    final GymOffer b = await api.createProviderOffer(
      providerId: 'iron-house',
      title: 'التاني',
      subtitle: '',
      priceBefore: 1800,
      priceAfter: 1200,
      durationValue: 7,
      durationUnit: OfferDurationUnit.days,
    );
    expect(a.id, isNot(b.id));
    // Removing one leaves the other where it was.
    await api.removeProviderOffer(providerId: 'iron-house', offerId: b.id);
    final List<GymOffer> left = await api.providerOffers('iron-house');
    expect(left.map((GymOffer o) => o.id).toList(), <String>[a.id]);
  });
}
