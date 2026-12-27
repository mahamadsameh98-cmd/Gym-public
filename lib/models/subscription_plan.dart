/// One plan the platform sells a gym: a duration and its price.
///
/// The gym does not type an old price and does not type a discount. The old
/// price is the monthly rate times the number of months, and the saving is
/// computed from those two numbers, so the annual plan reads 7,500 against
/// 9,000 and 17% because that is what the arithmetic says, not because someone
/// wrote 17%.
///
/// A plan with no discount has no old price at all, rather than an old price
/// equal to the new one: "nothing off" is shown as nothing, not as 0%.
class SubscriptionPlan {
  const SubscriptionPlan({required this.months, required this.price});

  /// The duration, in months. One is the monthly plan, and its price is the
  /// monthly rate every other plan is compared against.
  final int months;

  /// What the gym pays for the whole duration, in whole pounds.
  final int price;

  /// Paying monthly for the same number of months.
  int oldPriceFrom(int monthlyPrice) => monthlyPrice * months;

  /// Whether this plan costs less than paying monthly for the same duration.
  bool hasDiscountFrom(int monthlyPrice) =>
      price > 0 && price < oldPriceFrom(monthlyPrice);

  /// The saving as a whole percentage, or null when the plan has none.
  int? savingsPercentFrom(int monthlyPrice) {
    if (!hasDiscountFrom(monthlyPrice)) {
      return null;
    }
    final int full = oldPriceFrom(monthlyPrice);
    return ((full - price) * 100 / full).round();
  }

  /// "3 شهور" / "شهر" / "سنة" / "3 سنين".
  String get durationLabel {
    if (months == 1) {
      return 'شهر';
    }
    if (months == 12) {
      return 'سنة';
    }
    if (months % 12 == 0) {
      return '${months ~/ 12} سنين';
    }
    return '$months شهور';
  }

  Map<String, dynamic> toJson() =>
      <String, dynamic>{'months': months, 'price': price};

  static SubscriptionPlan? fromJson(Map<String, dynamic> json) {
    final Object? months = json['months'];
    final Object? price = json['price'];
    if (months is! int || price is! int || months <= 0 || price < 0) {
      return null;
    }
    return SubscriptionPlan(months: months, price: price);
  }
}

/// The monthly rate every other plan is measured against: the price of the
/// one-month plan, or zero when the owner has not set one.
int monthlyRateOf(List<SubscriptionPlan> plans) {
  for (final SubscriptionPlan p in plans) {
    if (p.months == 1) {
      return p.price;
    }
  }
  return 0;
}

/// The plans a fresh install starts with.
///
/// Seeds, not constants: the owner edits every one of them, adds durations and
/// removes them, and nothing in the app reads these numbers as fixed. They are
/// here so the screen has something real to show on the first open.
const List<SubscriptionPlan> seedPlans = <SubscriptionPlan>[
  SubscriptionPlan(months: 1, price: 750),
  SubscriptionPlan(months: 3, price: 2100),
  SubscriptionPlan(months: 6, price: 3990),
  SubscriptionPlan(months: 12, price: 7500),
  SubscriptionPlan(months: 36, price: 20250),
];
