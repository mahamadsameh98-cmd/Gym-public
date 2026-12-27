// The provider's price: two numbers he types, a unit he picks, and a
// percentage nobody types.
//
// The card, the list and his own screen read the same pair, so the discount on
// a member's card can never be a number the provider did not offer.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/provider_price_store.dart';
import 'package:gym_reach/features/dashboards/provider_prices_screen.dart';
import 'package:gym_reach/models/priced_item.dart';
import 'package:gym_reach/models/provider_price.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/price_pair_line.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: child,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the discount comes off the pair, never off a typed number', () {
    const ProviderPrice off = ProviderPrice(
      priced: PricedItem(price: 1450, priceBefore: 1800),
      unit: PriceUnit.month,
    );
    expect(off.discounted, isTrue);
    expect(off.savingsPercent, 19);
    expect(off.label, '1,450 ج.م / شهر');

    // An old price that is not higher is not a discount: no old price shows.
    const ProviderPrice none =
        ProviderPrice(priced: PricedItem(price: 1450, priceBefore: 1450));
    expect(none.discounted, isFalse);
    expect(none.savingsPercent, isNull);
  });

  test('the store keeps the pair and the unit, and reads them back', () async {
    final ProviderPriceStore store = ProviderPriceStore();
    await store.write(
        'c-ahmed',
        const ProviderPrice(
            priced: PricedItem(price: 250, priceBefore: 300),
            unit: PriceUnit.session));
    final ProviderPrice? back = await store.read('c-ahmed');
    expect(back, isNotNull);
    expect(back!.priced.price, 250);
    expect(back.priced.priceBefore, 300);
    expect(back.unit, PriceUnit.session);
    expect(back.savingsPercent, 17);

    await store.clear('c-ahmed');
    expect(await store.read('c-ahmed'), isNull,
        reason: 'no price at all, rather than a zero a member reads as free');
  });

  testWidgets('the line shows the old price struck through and the discount',
      (tester) async {
    await _pump(
      tester,
      const Scaffold(
        body: PricePairLine(
          price: ProviderPrice(
              priced: PricedItem(price: 1450, priceBefore: 1800),
              unit: PriceUnit.month),
        ),
      ),
    );
    expect(find.textContaining('1,450 ج.م / شهر'), findsOneWidget);
    expect(find.textContaining('1,800 ج.م'), findsOneWidget);
    expect(find.textContaining('خصم 19%'), findsOneWidget);
  });

  testWidgets('the line shows no old price when there is no discount',
      (tester) async {
    await _pump(
      tester,
      const Scaffold(
        body: PricePairLine(
          price: ProviderPrice(priced: PricedItem(price: 250)),
        ),
      ),
    );
    expect(find.textContaining('250 ج.م / حصة'), findsOneWidget);
    expect(find.textContaining('خصم'), findsNothing);
  });

  testWidgets('he types the pair, picks the unit, and it is saved',
      (tester) async {
    await _pump(tester,
        const ProviderPricesScreen(providerId: 'c-ahmed'));

    // More than the pair supports is refused, and says why.
    await tester.enterText(find.byKey(const Key('price-now-field')), '1450');
    await tester.enterText(find.byKey(const Key('price-was-field')), '1200');
    await tester.tap(find.byKey(const Key('price-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('لازم يكون أعلى'), findsOneWidget);
    expect(await ProviderPriceStore().read('c-ahmed'), isNull);

    await tester.enterText(find.byKey(const Key('price-was-field')), '1800');
    await tester.tap(find.byKey(const Key('price-unit-month')));
    await tester.pumpAndSettle();
    // The preview shows the card's own line before he saves.
    expect(find.textContaining('1,450 ج.م / شهر'), findsOneWidget);
    expect(find.textContaining('خصم 19%'), findsWidgets);

    await tester.tap(find.byKey(const Key('price-save')));
    await tester.pumpAndSettle();

    final ProviderPrice? saved = await ProviderPriceStore().read('c-ahmed');
    expect(saved, isNotNull);
    expect(saved!.priced.price, 1450);
    expect(saved.priced.priceBefore, 1800);
    expect(saved.unit, PriceUnit.month);
    expect(find.textContaining('الخصم اللي هيظهر على الكارت'), findsOneWidget);
  });
}
