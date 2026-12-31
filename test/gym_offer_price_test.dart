import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/gym_offer_store.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  GymOffer offer({
    required int before,
    required int after,
    Duration runs = const Duration(days: 7),
    Duration written = Duration.zero,
  }) =>
      GymOffer(
        id: 'go-1',
        gymId: 'iron-house',
        title: 'أسبوع بسعر أقل',
        subtitle: 'لأول 20 مشترك',
        createdAt: DateTime.now().subtract(written),
        priceBefore: before,
        priceAfter: after,
        durationValue: runs.inDays,
        durationUnit: OfferDurationUnit.days,
      );

  test('an offer written in the gym session is the gym own record', () async {
    // The gym's own session writes the offer to the device.
    await GymOfferStore().add(offer(before: 2000, after: 1500));
    // Any later session reads it as the gym's offer. It is not placed on the
    // member's home carousel, which is the platform's inventory.
    final MockApiClient member = MockApiClient(latency: Duration.zero);
    final List<GymOffer> mine = await member.providerOffers('iron-house');
    expect(mine.any((GymOffer o) => o.title == 'أسبوع بسعر أقل'), isTrue);
    expect((await member.homeFeed()).offers.any((Offer o) => o.title == 'أسبوع بسعر أقل'),
        isFalse);
  });

  test('the plan the offer prices shows the offered price, struck list price',
      () async {
    await GymOfferStore().add(offer(before: 2000, after: 1500));
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<PlanOffer> offers = await api.planOffers('iron-house');
    final PlanOffer monthly =
        offers.firstWhere((PlanOffer o) => o.plan.period == PlanPeriod.monthly);
    expect(monthly.price, 1500);
    expect(monthly.listPrice, 2000);
    expect(monthly.discounted, isTrue);
    expect(monthly.badge, 'عرض الجيم');
    expect(monthly.note, contains('أسبوع بسعر أقل'));
    // A plan the offer does not price keeps its own price.
    final PlanOffer daily =
        offers.firstWhere((PlanOffer o) => o.plan.period == PlanPeriod.daily);
    expect(daily.discounted, isFalse);
  });

  test('subscribing while the offer runs charges the offered price', () async {
    await GymOfferStore().add(offer(before: 2000, after: 1500));
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // This file is about the price an offer charges, not about who may book:
    // the free period is a calendar window and a test that leans on it passes
    // on the 30th and fails on the 31st. The gate itself is tested in
    // subscription_gate_test.dart.
    api.grant(Grant.premium);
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
    expect(booking.amount, 1500);
  });

  test('a finished offer changes nothing', () async {
    // Written ten days ago to run for one day: it has finished.
    await GymOfferStore().add(offer(
      before: 2000,
      after: 1500,
      runs: const Duration(days: 1),
      written: const Duration(days: 10),
    ));
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<PlanOffer> offers = await api.planOffers('iron-house');
    final PlanOffer monthly =
        offers.firstWhere((PlanOffer o) => o.plan.period == PlanPeriod.monthly);
    expect(monthly.price, 2000);
    expect(monthly.discounted, isFalse);
  });
}
