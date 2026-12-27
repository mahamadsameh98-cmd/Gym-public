// A gym writes its own offers, and only while the platform owner has its
// offers switch on. A sponsored platform ad is a different record entirely.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/dashboard.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a gym with the offers grant on writes, lists and removes its own offer',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // The seeded iron gym ships with the owner's offers switch on.
    final GymDashboard dash = await api.gymDashboard('iron-house');
    expect(dash.offersEnabled, isTrue);

    final GymOffer offer = await api.createGymOffer(
      gymId: 'iron-house',
      title: 'أسبوع مجاني للطرفين',
      subtitle: 'اعزم صاحبك واتدربوا أسبوع.',
    );
    expect(offer.gymId, 'iron-house');
    expect((await api.gymOffers('iron-house')).single.title,
        'أسبوع مجاني للطرفين');

    await api.removeGymOffer(gymId: 'iron-house', offerId: offer.id);
    expect(await api.gymOffers('iron-house'), isEmpty);
  });

  test('the same gym cannot publish once the owner revokes the grant',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
      providerId: 'p-iron',
      grant: 'offers',
      enabled: false,
    );
    expect((await api.gymDashboard('iron-house')).offersEnabled, isFalse);
    await expectLater(
      api.createGymOffer(
        gymId: 'iron-house',
        title: 'عرض بعد السحب',
        subtitle: '',
      ),
      throwsA(isA<Exception>()),
    );
    expect(await api.gymOffers('iron-house'), isEmpty);

    // The owner switches it back on and the same gym can publish again.
    await api.setProviderGrant(
      providerId: 'p-iron',
      grant: 'offers',
      enabled: true,
    );
    final GymOffer again = await api.createGymOffer(
      gymId: 'iron-house',
      title: 'عرض بعد الرجوع',
      subtitle: '',
    );
    expect(again.title, 'عرض بعد الرجوع');
  });

  test('a gym with no grant cannot publish, and offers stay per gym', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await expectLater(
      api.createGymOffer(gymId: 'fit-zone', title: 'عرض', subtitle: ''),
      throwsA(isA<Exception>()),
    );
    final GymOffer iron = await api.createGymOffer(
      gymId: 'iron-house',
      title: 'عرض أيرون',
      subtitle: '',
    );
    // Written by one gym, it does not appear under another.
    expect(await api.gymOffers('fit-zone'), isEmpty);
    expect((await api.gymOffers('iron-house')).single.id, iron.id);
  });

  test('prices and a duration are refused while the owner keeps them closed',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // The seeded gym has offers on, prices and duration off.
    await expectLater(
      api.createGymOffer(
        gymId: 'iron-house',
        title: 'عرض بسعر',
        subtitle: '',
        priceBefore: 2000,
        priceAfter: 1500,
      ),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      api.createGymOffer(
        gymId: 'iron-house',
        title: 'عرض بمدة',
        subtitle: '',
        durationValue: 7,
      ),
      throwsA(isA<Exception>()),
    );

    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'duration', enabled: true);

    final GymOffer offer = await api.createGymOffer(
      gymId: 'iron-house',
      title: 'عرض كامل',
      subtitle: 'أسبوع واحد',
      priceBefore: 2000,
      priceAfter: 1500,
      durationValue: 7,
      durationUnit: OfferDurationUnit.days,
    );
    expect(offer.priceBefore, 2000);
    expect(offer.priceAfter, 1500);
    expect(offer.hasDuration, isTrue);
    expect(offer.isExpiredAt(DateTime.now()), isFalse);

    // An offer past its end stays in the list, expired, not deleted.
    final GymOffer stale = GymOffer(
      id: 'go-stale',
      gymId: 'iron-house',
      title: 'عرض قديم',
      subtitle: '',
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
      durationValue: 1,
    );
    expect(stale.isExpiredAt(DateTime.now()), isTrue);
  });

  test('the price after a discount cannot be higher than the price before it',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    await expectLater(
      api.createGymOffer(
        gymId: 'iron-house',
        title: 'عرض مقلوب',
        subtitle: '',
        priceBefore: 1000,
        priceAfter: 1500,
      ),
      throwsA(isA<Exception>()),
    );
  });

  test('a coach writes and removes its own offer through the same rules',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // The seeded coach has no offers grant.
    await expectLater(
      api.createProviderOffer(
        providerId: 'p-ahmed',
        title: 'باكدج حصص',
        subtitle: '',
      ),
      throwsA(isA<Exception>()),
    );
    await api.setProviderGrant(
        providerId: 'p-ahmed', grant: 'offers', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-ahmed', grant: 'prices', enabled: true);
    final GymOffer offer = await api.createProviderOffer(
      providerId: 'p-ahmed',
      title: 'باكدج حصص',
      subtitle: '8 حصص',
      priceBefore: 800,
      priceAfter: 600,
    );
    expect((await api.providerOffers('p-ahmed')).single.id, offer.id);
    // A gym's offers and a coach's never mix.
    expect(await api.providerOffers('iron-house'), isEmpty);
    await api.removeProviderOffer(providerId: 'p-ahmed', offerId: offer.id);
    expect(await api.providerOffers('p-ahmed'), isEmpty);
  });
}
