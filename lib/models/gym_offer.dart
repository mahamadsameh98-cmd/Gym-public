/// How long an offer runs for. The provider picks the number and the unit.
enum OfferDurationUnit { hours, days }

extension OfferDurationUnitLabel on OfferDurationUnit {
  String get label => this == OfferDurationUnit.hours ? 'ساعات' : 'أيام';
}

/// An offer a provider writes for itself.
///
/// It is the provider's own content: it sets the words, the price before and
/// after the discount, and how long the offer runs. The platform only decides
/// whether the provider is allowed to publish offers, prices and a duration at
/// all. A sponsored platform ad is a different thing with a different owner, so
/// the two never share a record.
class GymOffer {
  const GymOffer({
    required this.id,
    required this.gymId,
    required this.title,
    required this.subtitle,
    required this.createdAt,
    this.priceBefore = 0,
    this.priceAfter = 0,
    this.durationValue = 0,
    this.durationUnit = OfferDurationUnit.days,
  });

  final String id;
  final String gymId;
  final String title;

  /// The terms in the provider's own words: what the member gets and any
  /// condition.
  final String subtitle;
  final DateTime createdAt;

  /// The price before the discount and the price after it, in pounds. Zero
  /// means the provider did not set a price.
  final int priceBefore;
  final int priceAfter;

  /// How long the offer runs, counted from [createdAt]. Zero means the offer
  /// was written without a duration, so it does not expire on its own.
  final int durationValue;
  final OfferDurationUnit durationUnit;

  bool get hasPrices => priceBefore > 0 || priceAfter > 0;
  bool get hasDuration => durationValue > 0;

  DateTime? get endsAt {
    if (!hasDuration) {
      return null;
    }
    return durationUnit == OfferDurationUnit.hours
        ? createdAt.add(Duration(hours: durationValue))
        : createdAt.add(Duration(days: durationValue));
  }

  /// A finished offer stays in the provider's list, faded, until the provider
  /// takes it down. It is never deleted for being old.
  bool isExpiredAt(DateTime now) {
    final DateTime? end = endsAt;
    return end != null && !now.isBefore(end);
  }

  Duration remainingAt(DateTime now) {
    final DateTime? end = endsAt;
    if (end == null) {
      return Duration.zero;
    }
    final Duration left = end.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'gymId': gymId,
        'title': title,
        'subtitle': subtitle,
        'createdAt': createdAt.toIso8601String(),
        'priceBefore': priceBefore,
        'priceAfter': priceAfter,
        'durationValue': durationValue,
        'durationUnit': durationUnit.name,
      };

  static GymOffer? fromJson(Map<String, dynamic> raw) {
    final Object? id = raw['id'];
    final Object? gymId = raw['gymId'];
    final Object? title = raw['title'];
    if (id is! String || gymId is! String || title is! String) {
      return null;
    }
    final Object? at = raw['createdAt'];
    return GymOffer(
      id: id,
      gymId: gymId,
      title: title,
      subtitle: raw['subtitle'] is String ? raw['subtitle'] as String : '',
      createdAt: at is String
          ? (DateTime.tryParse(at) ?? DateTime.now())
          : DateTime.now(),
      priceBefore: raw['priceBefore'] is int ? raw['priceBefore'] as int : 0,
      priceAfter: raw['priceAfter'] is int ? raw['priceAfter'] as int : 0,
      durationValue:
          raw['durationValue'] is int ? raw['durationValue'] as int : 0,
      durationUnit: raw['durationUnit'] == OfferDurationUnit.hours.name
          ? OfferDurationUnit.hours
          : OfferDurationUnit.days,
    );
  }
}
