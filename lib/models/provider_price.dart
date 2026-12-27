import '../util/format.dart';
import 'priced_item.dart';

/// The unit a provider prices in. A coach sells a session, a gym sells a
/// month or a day, and a supplement company sells a piece, so the unit is the
/// provider's own choice rather than one the app assumes for him.
enum PriceUnit { session, month, day, piece }

extension PriceUnitLabel on PriceUnit {
  /// What the price is for, as it reads after the number.
  String get label {
    switch (this) {
      case PriceUnit.session:
        return 'حصة';
      case PriceUnit.month:
        return 'شهر';
      case PriceUnit.day:
        return 'يوم';
      case PriceUnit.piece:
        return 'قطعة';
    }
  }

  /// The same unit in the form a picker needs, so two options never read the
  /// same.
  String get pickerLabel {
    switch (this) {
      case PriceUnit.session:
        return 'للحصة';
      case PriceUnit.month:
        return 'للشهر';
      case PriceUnit.day:
        return 'لليوم';
      case PriceUnit.piece:
        return 'للقطعة';
    }
  }
}

/// A provider's price: what it costs now, what it cost before when it is on
/// offer, and the unit it is charged in.
///
/// The percentage is never typed: it is read off the pair by [PricedItem], so a
/// card, a search result and the provider's own dashboard cannot disagree about
/// how big the discount is.
class ProviderPrice {
  const ProviderPrice({required this.priced, this.unit = PriceUnit.session});

  final PricedItem priced;
  final PriceUnit unit;

  bool get discounted => priced.discounted;

  int? get savingsPercent => priced.savingsPercent;

  /// "1,450 ج.م / شهر": the number, the currency and the unit, in that order.
  String get label => '${egp(priced.price)} / ${unit.label}';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'price': priced.price,
        if (priced.priceBefore != null) 'priceBefore': priced.priceBefore,
        'unit': unit.name,
      };

  static ProviderPrice? fromJson(Map<String, dynamic> json) {
    final Object? price = json['price'];
    if (price is! int || price <= 0) {
      return null;
    }
    final Object? before = json['priceBefore'];
    PriceUnit unit = PriceUnit.session;
    for (final PriceUnit u in PriceUnit.values) {
      if (u.name == json['unit']) {
        unit = u;
      }
    }
    return ProviderPrice(
      priced: PricedItem(
        price: price,
        priceBefore: before is int && before > price ? before : null,
      ),
      unit: unit,
    );
  }
}
