/// A price, and the price it had before when there is a discount.
///
/// One piece of arithmetic for the whole app: a gym plan, a supplement product
/// and anything else that goes on sale reads the same numbers the same way, so
/// a percentage can never be typed in one place and computed in another.
class PricedItem {
  const PricedItem({required this.price, this.priceBefore});

  /// What it costs now, in whole pounds.
  final int price;

  /// What it cost before, when it is on offer. Null or not higher than [price]
  /// means there is no discount, and a screen shows no old price at all rather
  /// than an old price equal to the new one.
  final int? priceBefore;

  bool get discounted => priceBefore != null && priceBefore! > price;

  /// The saving as a whole percentage, or null when there is none.
  int? get savingsPercent {
    if (!discounted) {
      return null;
    }
    final int full = priceBefore!;
    return ((full - price) * 100 / full).round();
  }

  /// What is taken off, in whole pounds.
  int? get saving => discounted ? priceBefore! - price : null;
}
