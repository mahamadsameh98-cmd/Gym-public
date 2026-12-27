// A gym writes its own ad for its own page: its own record, its own store, and
// nothing to do with the platform's sponsored slot.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_ad_store.dart';
import 'package:gym_reach/features/dashboards/gym_ads_tab.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/models/gym_ad.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The tab reads and writes through the device store, so a save lands a few
/// microtasks after the tap: pump until it has.
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _pump(WidgetTester tester,
    {required GymAdStore store, bool enabled = true}) async {
  tester.view.physicalSize = const Size(430, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: Scaffold(
        body: GymAdsTab(gymId: 'iron-house', enabled: enabled, store: store),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a gym writes an ad and it is kept as its own record',
      (tester) async {
    final GymAdStore store = GymAdStore();
    await _pump(tester, store: store);
    expect(find.byKey(const Key('gym-ads-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('gym-ad-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('gym-ad-headline')), 'أسبوع مجاني');
    await tester.enterText(
        find.byKey(const Key('gym-ad-link')), 'iron-house');
    await tester.tap(find.byKey(const Key('gym-ad-save')));
    await _settle(tester);

    final List<GymAd> saved = await store.read('iron-house');
    expect(saved, hasLength(1));
    expect(saved.single.headline, 'أسبوع مجاني');
    expect(saved.single.linkKind, GymAdLink.page);
    expect(saved.single.running, isTrue);
    expect(find.text('أسبوع مجاني'), findsOneWidget);
    expect(find.text('شغال'), findsOneWidget);
  });

  testWidgets('an external link has to be a real address', (tester) async {
    final GymAdStore store = GymAdStore();
    await _pump(tester, store: store);
    await tester.tap(find.byKey(const Key('gym-ad-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('gym-ad-headline')), 'عرض الشهر');
    await tester.tap(find.byKey(const Key('gym-ad-link-external')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('gym-ad-link')), 'example.com');
    await tester.tap(find.byKey(const Key('gym-ad-save')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('gym-ad-problem')), findsOneWidget);
    expect(await store.read('iron-house'), isEmpty);
  });

  testWidgets('a closed switch offers no composer and says why', (tester) async {
    final GymAdStore store = GymAdStore();
    await _pump(tester, store: store, enabled: false);

    final AppButton add = tester
        .widget<AppButton>(find.byKey(const Key('gym-ad-add')));
    expect(add.onPressed, isNull);
    expect(find.textContaining('مقفول'), findsOneWidget);
  });

  testWidgets('switching an ad off keeps it in the list and off the page',
      (tester) async {
    final GymAdStore store = GymAdStore();
    await store.save(const GymAd(
      id: 'a1',
      gymId: 'iron-house',
      headline: 'عرض',
      linkRef: 'iron-house',
    ));
    await _pump(tester, store: store);

    await tester.tap(find.byKey(const Key('gym-ad-toggle-a1')));
    await _settle(tester);

    final List<GymAd> after = await store.read('iron-house');
    expect(after.single.running, isFalse);
    expect(find.text('موقوف'), findsOneWidget);
    expect(find.text('عرض'), findsOneWidget,
        reason: 'it stays in the list, switched off');
  });

  test('the media kinds are the ones the app knows', () {
    expect(AdMedia.values, contains(AdMedia.image));
    expect(AdMedia.values, contains(AdMedia.video));
  });
}
