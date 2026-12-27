// The plan arithmetic, and the seeded numbers the owner overwrites.
//
// The rule: the old price is the monthly rate times the months, and the saving
// is computed from those two. Nobody types an old price or a percentage, and a
// plan with no discount has no old price rather than one equal to the new.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/platform_settings.dart';
import 'package:gym_reach/models/subscription_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the seeds read as the owner described them', () {
    const int monthly = 750;
    final Map<int, int> prices = <int, int>{
      for (final SubscriptionPlan p in seedPlans) p.months: p.price,
    };
    expect(prices[1], 750);
    expect(prices[3], 2100);
    expect(prices[6], 3990);
    expect(prices[12], 7500);
    expect(prices[36], 20250);
    expect(monthlyRateOf(seedPlans), monthly);

    final SubscriptionPlan year =
        seedPlans.firstWhere((SubscriptionPlan p) => p.months == 12);
    expect(year.oldPriceFrom(monthly), 9000);
    expect(year.savingsPercentFrom(monthly), 17);
    final SubscriptionPlan quarter =
        seedPlans.firstWhere((SubscriptionPlan p) => p.months == 3);
    expect(quarter.oldPriceFrom(monthly), 2250);
    expect(quarter.savingsPercentFrom(monthly), 7);
  });

  test('a plan with no discount has no old price at all', () {
    const SubscriptionPlan monthly = SubscriptionPlan(months: 1, price: 750);
    expect(monthly.hasDiscountFrom(750), isFalse);
    expect(monthly.savingsPercentFrom(750), isNull);
    // The same duration priced above the monthly rate is not a saving either.
    const SubscriptionPlan dearer = SubscriptionPlan(months: 2, price: 1600);
    expect(dearer.hasDiscountFrom(750), isFalse);
    expect(dearer.savingsPercentFrom(750), isNull);
  });

  test('the owner edits the plans, and only the owner', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    final PlatformSettings saved = await api.setPlans(<SubscriptionPlan>[
      const SubscriptionPlan(months: 1, price: 900),
      const SubscriptionPlan(months: 12, price: 9000),
      // A duration that was not in the seed at all.
      const SubscriptionPlan(months: 24, price: 16000),
    ]);
    expect(saved.monthlyRate, 900);
    final PlatformSettings stored = await api.platformSettings();
    expect(stored.plans.length, 3);
    expect(stored.plans.last.months, 24);
    expect(stored.plans.last.savingsPercentFrom(900), 26);

    await api.setActiveAccount('someone@gymreach.test');
    await expectLater(
      api.setPlans(<SubscriptionPlan>[const SubscriptionPlan(months: 1, price: 1)]),
      throwsA(isA<StateError>()),
    );
    expect((await api.platformSettings()).plans.length, 3);
  });

  test('a plan survives a round trip through the stored row', () {
    const PlatformSettings settings = PlatformSettings(plans: <SubscriptionPlan>[
      SubscriptionPlan(months: 1, price: 900),
      SubscriptionPlan(months: 6, price: 4800),
    ]);
    final PlatformSettings? back = PlatformSettings.fromJson(settings.toJson());
    expect(back, isNotNull);
    expect(back!.plans.length, 2);
    expect(back.plans[1].months, 6);
    expect(back.plans[1].price, 4800);
    // An older row with no plans falls back to the seeds rather than to none.
    final PlatformSettings? old =
        PlatformSettings.fromJson(<String, dynamic>{'gymSubscriptionPrice': 0});
    expect(old!.plans.length, seedPlans.length);
  });
}
