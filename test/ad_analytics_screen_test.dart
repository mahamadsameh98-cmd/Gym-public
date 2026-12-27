// The advertiser's own screen: four numbers, the window they cover, and one
// sentence per ad.
//
// The loader is injected here, so the screen can be read without a database;
// the numbers it shows are the ones the model computed.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/dashboards/ad_analytics_screen.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/models/ad_performance.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

SponsoredAd _ad(String id, {int cap = 0, int spent = 0}) => SponsoredAd(
      id: id,
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      headline: 'أسبوع مجاني $id',
      offer: 'لأول ٢٠ مشترك',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime.now().subtract(const Duration(days: 3)),
      endsAt: DateTime.now().add(const Duration(days: 4)),
      active: true,
      impressionsCap: cap,
      spentEgp: spent,
    );

Future<void> _pump(WidgetTester tester, Future<AdPortfolio> Function() load) async {
  tester.view.physicalSize = const Size(390 * 3, 1800 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext _, Widget? child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: AdAnalyticsScreen(providerId: 'iron-house', load: load),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the numbers, the window, and a sentence per ad', (tester) async {
    final DateTime first = DateTime(2026, 12, 10, 9);
    final DateTime last = DateTime(2026, 12, 12, 20);
    await _pump(tester, () async => AdPortfolio(rows: <AdPerformance>[
          AdPerformance(
              ad: _ad('A', cap: 1000, spent: 250),
              impressions: 250,
              taps: 8,
              firstAt: first,
              lastAt: last),
        ]));

    expect(find.byKey(const Key('ad-total-views')), findsOneWidget);
    expect(find.text('250'), findsWidgets);
    expect(find.text('8'), findsWidgets);
    expect(find.text('3%'), findsOneWidget, reason: '8 of 250');
    // The window the numbers cover is on the screen, not only in the model.
    final Finder period = find.byKey(const Key('ad-period-A'));
    expect(period, findsOneWidget);
    expect(tester.widget<Text>(period).data, contains('10'));
    expect(tester.widget<Text>(period).data, contains('12'));
    // What is left of his budget.
    expect(find.byKey(const Key('ad-budget-A')), findsOneWidget);
    // And the sentence.
    expect(find.byKey(const Key('ad-verdict-A')), findsOneWidget);
  });

  testWidgets('two views and no taps says it is too early', (tester) async {
    await _pump(tester, () async => AdPortfolio(rows: <AdPerformance>[
          AdPerformance(ad: _ad('B'), impressions: 2, taps: 0),
        ]));
    final Text verdict =
        tester.widget<Text>(find.byKey(const Key('ad-verdict-B')));
    expect(verdict.data, contains('لسه صغير'));
    expect(verdict.data, isNot(contains('عدّت')));
  });

  testWidgets('no ads says what to do next, not zeroes', (tester) async {
    await _pump(tester, () async => const AdPortfolio(rows: <AdPerformance>[]));
    expect(find.byKey(const Key('ad-analytics-empty')), findsOneWidget);
    expect(find.byKey(const Key('ad-total-views')), findsNothing);
  });
}
