// One discount arithmetic for plans and products.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/priced_item.dart';

void main() {
  test('a discount carries its percentage and its amount', () {
    const PricedItem p = PricedItem(price: 2000, priceBefore: 2500);
    expect(p.discounted, isTrue);
    expect(p.savingsPercent, 20);
    expect(p.saving, 500);
  });

  test('no discount means no old price and no percentage', () {
    const PricedItem full = PricedItem(price: 2000);
    expect(full.discounted, isFalse);
    expect(full.savingsPercent, isNull);
    expect(full.saving, isNull);
    // An old price equal to the new one is not a discount either.
    const PricedItem same = PricedItem(price: 2000, priceBefore: 2000);
    expect(same.discounted, isFalse);
    expect(same.savingsPercent, isNull);
  });

  test('it rounds like the plan arithmetic does', () {
    // 7,500 against 9,000 is 17%.
    expect(const PricedItem(price: 7500, priceBefore: 9000).savingsPercent, 17);
    // 2,100 against 2,250 is 7%.
    expect(const PricedItem(price: 2100, priceBefore: 2250).savingsPercent, 7);
  });
}
