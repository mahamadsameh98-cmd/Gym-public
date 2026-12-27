/// How long a plan runs for. The gym sets the prices, the app owns the periods.
enum PlanPeriod { daily, halfMonth, monthly, yearly }

extension PlanPeriodInfo on PlanPeriod {
  /// Short name, used in summaries and booking reviews.
  String get label {
    switch (this) {
      case PlanPeriod.daily:
        return 'يومي';
      case PlanPeriod.halfMonth:
        return 'نص شهري';
      case PlanPeriod.monthly:
        return 'شهري';
      case PlanPeriod.yearly:
        return 'سنوي';
    }
  }

  /// How many days the membership covers.
  int get days {
    switch (this) {
      case PlanPeriod.daily:
        return 1;
      case PlanPeriod.halfMonth:
        return 15;
      case PlanPeriod.monthly:
        return 30;
      case PlanPeriod.yearly:
        return 365;
    }
  }
}

/// One plan a gym sells. [priceOverride] is null when the price is derived
/// from the gym's own price list.
class Plan {
  const Plan({
    required this.id,
    required this.name,
    required this.durationLabel,
    required this.period,
    this.includesTrainer = false,
    this.priceOverride,
    this.includes = const <String>[],
  });

  final String id;
  final String name;
  final String durationLabel;
  final PlanPeriod period;
  final bool includesTrainer;
  final int? priceOverride;

  /// What the member gets, one line each, shown on the plans screen.
  final List<String> includes;

  int get days => period.days;

  /// What this plan costs at [gym]. Half-month is 60% of monthly, yearly is
  /// ten months' worth, matching the prototype.
  int priceFor(GymPrices gym) {
    if (priceOverride != null) {
      return priceOverride!;
    }
    switch (period) {
      case PlanPeriod.daily:
        return gym.dayPrice;
      case PlanPeriod.halfMonth:
        return (gym.monthPrice * 0.6).round();
      case PlanPeriod.monthly:
        return gym.monthPrice;
      case PlanPeriod.yearly:
        return gym.monthPrice * 10;
    }
  }
}

/// The slice of a gym a price calculation needs, so plans do not depend on the
/// whole gym model.
class GymPrices {
  const GymPrices({required this.dayPrice, required this.monthPrice});

  final int dayPrice;
  final int monthPrice;
}

/// A plan as the gym sells it today: price already worked out, plus the
/// marketing line the plans screen prints. Screens never compute a price
/// themselves, so a real backend can change pricing without touching the UI.
class PlanOffer {
  const PlanOffer({
    required this.plan,
    required this.price,
    this.listPrice,
    this.badge = '',
    this.note = '',
  });

  final Plan plan;
  final int price;

  /// Price before a discount, drawn struck through when higher than [price].
  final int? listPrice;
  final String badge;
  final String note;

  bool get discounted => listPrice != null && listPrice! > price;

  int get saving => discounted ? listPrice! - price : 0;
}
