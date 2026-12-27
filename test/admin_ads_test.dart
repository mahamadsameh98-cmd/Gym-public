// The admin writes an ad, sees it land in its placement, pauses it, and sees
// it stop being live. This is the screen flow; the database half is proven
// against the Firestore emulator, not here.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ads/ads_admin_store.dart';
import 'package:gym_reach/features/dashboards/admin_ads_screen.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

SponsoredAd _seed() => SponsoredAd(
      id: 'AD-1',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      headline: 'عرض أول شهر',
      offer: 'العرض لآخر الشهر.',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime.now().subtract(const Duration(days: 1)),
      endsAt: DateTime.now().add(const Duration(days: 10)),
      active: true,
      placement: AdPlacement.top,
    );

Widget _app(Widget home) {
  const AppTokens tokens = NavyTokens();
  return TokensScope(
    tokens: tokens,
    child: MaterialApp(
      theme: buildAppTheme(tokens),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: home,
    ),
  );
}

void main() {
  testWidgets('an ad is created into its placement and can be paused',
      (tester) async {
    tester.view.physicalSize = const Size(430, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MemoryAdsAdminStore store =
        MemoryAdsAdminStore(seed: <SponsoredAd>[_seed()]);
    await tester.pumpWidget(_app(AdminAdsScreen(store: store)));
    await tester.pumpAndSettle();

    // The four placements are all here, and the seed sits under the first.
    for (final AdPlacement p in AdPlacement.values) {
      expect(find.text(p.label), findsOneWidget);
    }
    expect(find.byKey(const Key('ad-row-AD-1')), findsOneWidget);

    // Write one into the pop-up placement.
    await tester.tap(find.byKey(const Key('ad-add-popup')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('ad-field-headline')), 'خصم 20%');
    await tester.enterText(find.byKey(const Key('ad-field-offer')), 'آخر الشهر');
    await tester.tap(find.byKey(const Key('ad-save')));
    await tester.pumpAndSettle();

    // It is in the list now, in the pop-up sub-section.
    expect(find.text('خصم 20%'), findsOneWidget);
    final List<SponsoredAd> rows = await store.watchAds().first;
    final SponsoredAd made =
        rows.firstWhere((SponsoredAd a) => a.headline == 'خصم 20%');
    expect(made.placement, AdPlacement.popup);
    expect(made.active, isTrue);

    // Pausing takes it out of the live count without deleting the record.
    await tester.tap(find.byKey(Key('ad-pause-${made.id}')));
    await tester.pumpAndSettle();
    final List<SponsoredAd> after = await store.watchAds().first;
    final SponsoredAd paused =
        after.firstWhere((SponsoredAd a) => a.id == made.id);
    expect(paused.active, isFalse);
    expect(paused.endedEarly, isTrue);
    expect(find.byKey(Key('ad-row-${made.id}')), findsOneWidget);
  });
}
