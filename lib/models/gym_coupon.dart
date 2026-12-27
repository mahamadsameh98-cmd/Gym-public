/// A discount code a gym owner writes for his own gym.
///
/// Four things and nothing else: what it takes off (a percentage or a fixed
/// amount), the most it may ever take off one subscription, how many times it
/// may be used, and the gym it belongs to. A code from another gym does not
/// apply here, and a code that has spent its uses does not apply at all.
library;

enum CouponKind { percent, fixed }

class GymCoupon {
  const GymCoupon({
    required this.id,
    required this.gymId,
    required this.code,
    required this.kind,
    required this.value,
    required this.cap,
    required this.usageLimit,
    this.usedCount = 0,
    required this.createdAt,
  });

  final String id;
  final String gymId;

  /// Stored and matched upper case, so a member typing «summer» gets SUMMER.
  final String code;

  final CouponKind kind;

  /// A percentage when [kind] is percent, an EGP amount when it is fixed.
  final int value;

  /// The most this code can ever take off one subscription, in EGP.
  final int cap;

  final int usageLimit;
  final int usedCount;
  final DateTime createdAt;

  bool get isPercent => kind == CouponKind.percent;
  bool get isSpent => usedCount >= usageLimit;
  int get usesLeft => usageLimit - usedCount;

  /// What this code takes off a plan priced [price].
  ///
  /// A fixed amount is capped the same way a percentage is, and neither can
  /// take off more than the price itself: a 500-pound code on a 300-pound plan
  /// makes the plan free, not negative.
  int discountFor(int price) {
    if (price <= 0 || isSpent) {
      return 0;
    }
    final int raw = isPercent ? (price * value) ~/ 100 : value;
    final int capped = raw > cap ? cap : raw;
    return capped > price ? price : capped;
  }

  /// The same saving written as a percentage, rounded down so the number a
  /// member reads never claims more than he gets: 200 off a 1000 plan reads as
  /// 20%, and 199 off the same plan reads as 19%.
  int percentFor(int price) => price <= 0 ? 0 : (discountFor(price) * 100) ~/ price;

  /// What the owner wrote, in his own terms: a rate or an amount.
  String get valueLabel => isPercent ? '$value%' : '${value} ج.م';

  GymCoupon withUse() => GymCoupon(
        id: id,
        gymId: gymId,
        code: code,
        kind: kind,
        value: value,
        cap: cap,
        usageLimit: usageLimit,
        usedCount: usedCount + 1,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'gymId': gymId,
        'code': code,
        'kind': kind.name,
        'value': value,
        'cap': cap,
        'usageLimit': usageLimit,
        'usedCount': usedCount,
        'createdAt': createdAt.toIso8601String(),
      };

  static GymCoupon? fromJson(Map<String, dynamic> raw) {
    final Object? id = raw['id'];
    final Object? gymId = raw['gymId'];
    final Object? code = raw['code'];
    final Object? kind = raw['kind'];
    final Object? value = raw['value'];
    final Object? cap = raw['cap'];
    final Object? limit = raw['usageLimit'];
    final Object? createdAt = raw['createdAt'];
    if (id is! String ||
        gymId is! String ||
        code is! String ||
        value is! int ||
        cap is! int ||
        limit is! int ||
        createdAt is! String) {
      return null;
    }
    final CouponKind? parsed = CouponKind.values
        .where((CouponKind k) => k.name == kind)
        .firstOrNull;
    final DateTime? made = DateTime.tryParse(createdAt);
    if (parsed == null || made == null) {
      return null;
    }
    final Object? used = raw['usedCount'];
    return GymCoupon(
      id: id,
      gymId: gymId,
      code: code,
      kind: parsed,
      value: value,
      cap: cap,
      usageLimit: limit,
      usedCount: used is int ? used : 0,
      createdAt: made,
    );
  }
}

/// A code is matched the way a member types it: trimmed, and case-blind.
String normalizeCouponCode(String raw) => raw.trim().toUpperCase();
