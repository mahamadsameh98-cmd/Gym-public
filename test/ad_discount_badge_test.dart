// The discount is computed from the two prices, and it appears only when there
// are two. One price is a price, not a discount.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/home/customer_home_screen.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

SponsoredAd _ad({int? priceNew, int? priceOld}) => SponsoredAd(
      id: 'AD-1',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      headline: 'عرض أول شهر',
      offer: 'العرض لآخر الشهر.',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime(2026, 12, 1),
      endsAt: DateTime(2026, 12, 31),
      active: true,
      priceNew: priceNew,
      priceOld: priceOld,
    );

Widget _slot(SponsoredAd ad) {
  const AppTokens tokens = NavyTokens();
  return TokensScope(
    tokens: tokens,
    child: MaterialApp(
      theme: buildAppTheme(tokens),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: Scaffold(
        body: AdSlot(
          ads: <SponsoredAd>[ad],
          onOpenGym: (String _) {},
          onOpenCoach: (String _) {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('two prices show a computed discount', (tester) async {
    await tester.pumpWidget(_slot(_ad(priceNew: 2000, priceOld: 2400)));
    await tester.pump();
    // 400 off 2400 is 16.7%, which reads as 17. The number is wrapped for
    // direction, so the badge's own text is what gets checked.
    final Finder badge = find.byKey(const Key('ad-discount-badge'));
    expect(badge, findsOneWidget);
    final Text label = tester.widget<Text>(
        find.descendant(of: badge, matching: find.byType(Text)));
    expect(label.data, contains('17'));
    expect(label.data, contains('خصم'));
  });

  testWidgets('one price shows no discount badge', (tester) async {
    await tester.pumpWidget(_slot(_ad(priceNew: 2000)));
    await tester.pump();
    expect(find.byKey(const Key('ad-discount-badge')), findsNothing);
    expect(find.textContaining('خصم'), findsNothing);
  });

  testWidgets('no price shows neither', (tester) async {
    await tester.pumpWidget(_slot(_ad()));
    await tester.pump();
    expect(find.byKey(const Key('ad-discount-badge')), findsNothing);
  });
}
