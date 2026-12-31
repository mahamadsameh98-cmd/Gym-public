// Item 9: the gym sets its own day and month prices, and the member side
// prices every plan from them.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/gym_prices_store.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<MockApiClient> openPrices() async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    // What this file is about is the price a booking charges, not who may
    // book: the free period is a calendar window, and a test that leans on it
    // passes on the 30th and fails on the 31st. The gate itself is tested in
    // subscription_gate_test.dart.
    api.grant(Grant.premium);
    return api;
  }

  test('the gym writes its day and month price and reads them back', () async {
    final MockApiClient api = await openPrices();
    final GymPrices saved = await api.setGymPrices(
        gymId: 'iron-house', dayPrice: 300, monthPrice: 2400);
    expect(saved.dayPrice, 300);
    expect(saved.monthPrice, 2400);

    final Gym? gym = await api.gym('iron-house');
    expect(gym!.dayPrice, 300);
    expect(gym.monthPrice, 2400);
    final GymPrices again = await api.gymPrices('iron-house');
    expect(again.dayPrice, 300);
    expect(again.monthPrice, 2400);
  });

  test('every plan is priced from the prices the gym set', () async {
    final MockApiClient api = await openPrices();
    await api.setGymPrices(
        gymId: 'iron-house', dayPrice: 300, monthPrice: 2400);
    final List<PlanOffer> offers = await api.planOffers('iron-house');
    final PlanOffer daily =
        offers.firstWhere((PlanOffer o) => o.plan.period == PlanPeriod.daily);
    final PlanOffer monthly =
        offers.firstWhere((PlanOffer o) => o.plan.period == PlanPeriod.monthly);
    final PlanOffer half = offers
        .firstWhere((PlanOffer o) => o.plan.period == PlanPeriod.halfMonth);
    expect(daily.price, 300);
    expect(monthly.price, 2400);
    // Half a month stays 60% of the month the gym set.
    expect(half.price, 1440);
  });

  test('a subscription after the change charges the new price', () async {
    final MockApiClient api = await openPrices();
    await api.setGymPrices(
        gymId: 'iron-house', dayPrice: 300, monthPrice: 2400);
    final GymProfile profile = await api.gymProfile('iron-house');
    final Booking booking = await api.createBooking(
      BookingRequest(
        gymId: 'iron-house',
        branchId: profile.branches.first.id,
        planId: 'm',
        startDate: DateTime.now(),
        paymentMethod: PaymentMethod.atGym,
      ),
    );
    expect(booking.amount, 2400);
  });

  test('prices written in one session are what the next session reads',
      () async {
    await GymPricesStore()
        .write('iron-house', const GymPrices(dayPrice: 320, monthPrice: 2600));
    final MockApiClient later = MockApiClient(latency: Duration.zero);
    final GymPrices prices = await later.gymPrices('iron-house');
    expect(prices.dayPrice, 320);
    expect(prices.monthPrice, 2600);
  });

  test('with the prices capability closed the gym cannot write prices',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: false);
    await expectLater(
      api.setGymPrices(gymId: 'iron-house', dayPrice: 300, monthPrice: 2400),
      throwsA(isA<ProfileFailure>()),
    );
    // Nothing was written.
    final Gym? gym = await api.gym('iron-house');
    expect(gym!.monthPrice, isNot(2400));
  });

  test('a price of zero for both is refused rather than saved', () async {
    final MockApiClient api = await openPrices();
    await expectLater(
      api.setGymPrices(gymId: 'iron-house', dayPrice: 0, monthPrice: 0),
      throwsA(isA<ProfileFailure>()),
    );
  });
}
