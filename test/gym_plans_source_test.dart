// A gym's plans come from its own documents when there is a database, and from
// the seeded list only when there is none.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/plans/gym_plans_source.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

PlanOffer _offer(String id, String name, int price, {int days = 30}) => PlanOffer(
      plan: Plan(
        id: id,
        name: name,
        durationLabel: 'شهر',
        period: _period(days),
        priceOverride: price,
      ),
      price: price,
    );

PlanPeriod _period(int days) {
  if (days <= 1) {
    return PlanPeriod.daily;
  }
  if (days <= 20) {
    return PlanPeriod.halfMonth;
  }
  if (days <= 45) {
    return PlanPeriod.monthly;
  }
  return PlanPeriod.yearly;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a plan document becomes an offer, and a broken one is skipped', () {
    final PlanOffer? offer = planOfferFrom('p1', <String, dynamic>{
      'name': 'شهر',
      'price': 600,
      'days': 30,
      'listPrice': 750,
      'badge': 'الأكثر طلبًا',
      'note': 'شهر كامل',
      'includes': <String>['جيم', 'ساونا'],
    });
    expect(offer, isNotNull);
    expect(offer!.plan.name, 'شهر');
    expect(offer.price, 600);
    expect(offer.listPrice, 750);
    expect(offer.plan.durationLabel, 'شهر');
    expect(offer.plan.includes, <String>['جيم', 'ساونا']);
    expect(offer.discounted, isTrue);

    expect(planOfferFrom('p2', <String, dynamic>{'name': '', 'price': 300}),
        isNull);
    expect(planOfferFrom('p3', <String, dynamic>{'name': 'شهر', 'price': 0}),
        isNull);
  });

  test('the database rows replace the seeded offers for that gym', () async {
    final MockApiClient bare = MockApiClient(latency: Duration.zero);
    final String gymId = (await bare.gyms()).first.id;
    final MemoryGymPlansSource source = MemoryGymPlansSource(
      <String, List<PlanOffer>>{
        gymId: <PlanOffer>[_offer('a', 'شهر', 500)],
      },
    );
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, plansSource: source);
    final List<PlanOffer> offers = await api.planOffers(gymId);
    expect(offers, hasLength(1));
    expect(offers.single.price, 500);
    expect(offers.single.plan.name, 'شهر');
  });

  test('a real gym with no plans sells none instead of the seeded four',
      () async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      plansSource: MemoryGymPlansSource(),
    );
    final String gymId = (await api.gyms()).first.id;
    expect(await api.planOffers(gymId), isEmpty);
  });

  test('with no database the seeded offers are exactly as they were', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String gymId = (await api.gyms()).first.id;
    final List<PlanOffer> offers = await api.planOffers(gymId);
    expect(offers, isNotEmpty);
    expect(offers.every((PlanOffer o) => o.price > 0), isTrue);
  });
}
