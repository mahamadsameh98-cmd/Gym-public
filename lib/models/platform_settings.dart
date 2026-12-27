import 'money.dart';
import 'subscription_plan.dart';

/// The two platform-wide numbers, side by side and never added together.
///
/// They are different things: [fees] is what the platform takes from each
/// transaction, and [gymSubscriptionPrice] is what a gym pays to be on the
/// platform at all. The same value applies to every gym, not negotiated per
/// gym.
///
/// PENDING THE OWNER'S ANSWER, kept in this one place: whether the gym
/// subscription is monthly or yearly, and whether there is one price or several
/// plans by gym size. Until he answers, [gymSubscriptionPeriodLabel] says so in
/// words rather than guessing a period, and no screen multiplies the price by
/// anything.
class PlatformSettings {
  const PlatformSettings({
    this.fees = PlatformFees.standard,
    this.gymSubscriptionPrice = 0,
    this.freeDays = seedFreeDays,
    this.freeOpenEnded = false,
    this.plans = seedPlans,
  });

  final PlatformFees fees;

  /// What a gym pays to be on the platform, in whole pounds. Zero means the
  /// owner has not set it.
  final int gymSubscriptionPrice;

  /// The period is not decided yet, so it is not assumed.
  static const String gymSubscriptionPeriodLabel = 'المدة لسه بتتحدد';

  bool get gymSubscriptionSet => gymSubscriptionPrice > 0;

  /// The free period every new account gets: gym, coach and member alike. It
  /// is a platform-wide number of days, not a per-account favour, and it runs
  /// before any payment. During it the account is a full account: no premium
  /// label and no payment prompt.
  final int freeDays;

  /// The same setting, open-ended: the period does not end. An open end is a
  /// real answer, so it is stored as itself rather than as a very large number
  /// of days.
  final bool freeOpenEnded;

  /// What the platform sells a gym: a duration and its price, edited by the
  /// owner. The seeds are a starting point, not a rule.
  final List<SubscriptionPlan> plans;

  /// The monthly rate the other plans are measured against.
  int get monthlyRate => monthlyRateOf(plans);

  /// The seeded default: 30 days. A starting number the owner overwrites, not
  /// a constant the app relies on.
  static const int seedFreeDays = 30;

  /// Whether the owner has set a free period at all. Zero days and no open end
  /// means he has not, and no account is given one.
  bool get freePeriodSet => freeOpenEnded || freeDays > 0;

  /// When a period that starts at [start] ends, or null when it does not end.
  DateTime? freePeriodEnd(DateTime start) => freeOpenEnded || freeDays <= 0
      ? null
      : start.add(Duration(days: freeDays));

  /// Whether an account that started at [start] is still inside its free
  /// period at [at].
  bool coversAt(DateTime start, DateTime at) {
    if (!freePeriodSet) {
      return false;
    }
    if (freeOpenEnded) {
      return true;
    }
    return start.add(Duration(days: freeDays)).isAfter(at);
  }

  PlatformSettings copyWith({
    PlatformFees? fees,
    int? gymSubscriptionPrice,
    int? freeDays,
    bool? freeOpenEnded,
    List<SubscriptionPlan>? plans,
  }) =>
      PlatformSettings(
        fees: fees ?? this.fees,
        gymSubscriptionPrice: gymSubscriptionPrice ?? this.gymSubscriptionPrice,
        freeDays: freeDays ?? this.freeDays,
        freeOpenEnded: freeOpenEnded ?? this.freeOpenEnded,
        plans: plans ?? this.plans,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fees': fees.toJson(),
        'gymSubscriptionPrice': gymSubscriptionPrice,
        'freeDays': freeDays,
        'freeOpenEnded': freeOpenEnded,
        'plans': <Map<String, dynamic>>[
          for (final SubscriptionPlan p in plans) p.toJson(),
        ],
      };

  static PlatformSettings? fromJson(Map<String, dynamic> json) {
    final Object? price = json['gymSubscriptionPrice'];
    final Object? fees = json['fees'];
    final Object? freeDays = json['freeDays'];
    final Object? freeOpenEnded = json['freeOpenEnded'];
    final Object? plans = json['plans'];
    final List<SubscriptionPlan>? storedPlans = plans is List
        ? <SubscriptionPlan>[
            for (final Object? row in plans)
              if (row is Map<String, dynamic>)
                if (SubscriptionPlan.fromJson(row) != null)
                  SubscriptionPlan.fromJson(row)!,
          ]
        : null;
    return PlatformSettings(
      fees: fees is Map<String, dynamic>
          ? PlatformFees.fromJson(fees) ?? PlatformFees.standard
          : PlatformFees.standard,
      gymSubscriptionPrice: price is int ? price : 0,
      freeDays: freeDays is int ? freeDays : seedFreeDays,
      freeOpenEnded: freeOpenEnded is bool ? freeOpenEnded : false,
      plans: storedPlans ?? seedPlans,
    );
  }
}
