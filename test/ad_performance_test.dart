// What the advertiser is told about his own ad, in one sentence.
//
// The numbers are counts of documents the app wrote, and the sentence is the
// point: a person paying for an ad should not have to read a chart to learn
// that nobody tapped it.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/models/ad_performance.dart';

SponsoredAd _ad({int cap = 0, int spent = 0}) => SponsoredAd(
      id: 'ad-1',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      headline: 'أسبوع مجاني',
      offer: 'لأول ٢٠ مشترك',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime.now().subtract(const Duration(days: 3)),
      endsAt: DateTime.now().add(const Duration(days: 4)),
      active: true,
      impressionsCap: cap,
      spentEgp: spent,
    );

void main() {
  test('nobody saw it: the sentence says that, not zero per cent', () {
    final AdPerformance p = AdPerformance(ad: _ad(), impressions: 0, taps: 0);
    expect(p.ctrPercent, isNull,
        reason: 'a rate out of no views is unknown, not zero');
  });

  test('a thin sample says it is too early, not that people passed', () {
    final AdPerformance thin =
        AdPerformance(ad: _ad(), impressions: 2, taps: 0);
    expect(thin.tooEarly, isTrue);
    expect(thin.verdict, contains('لسه صغير'));
    expect(thin.verdict, isNot(contains('عدّت')),
        reason: 'two views is not a pattern');
  });

  test('seen and not tapped says so in words', () {
    final AdPerformance p =
        AdPerformance(ad: _ad(), impressions: 400, taps: 0);
    expect(p.ctrPercent, 0);
    expect(p.verdict, contains('400'));
    expect(p.verdict, contains('محدش داس عليه'));
  });

  test('a good ad and a weak ad are told apart', () {
    final AdPerformance good =
        AdPerformance(ad: _ad(), impressions: 200, taps: 10);
    final AdPerformance weak =
        AdPerformance(ad: _ad(), impressions: 400, taps: 1);
    expect(good.ctrPercent, 5);
    expect(weak.ctrPercent, 0);
    expect(good.verdict, contains('شغال كويس'));
    expect(weak.verdict, contains('محتاج تعديل'));
    expect(good.verdict, isNot(weak.verdict));
  });

  test('the budget left is counted from the cap, never below zero', () {
    expect(AdPerformance(ad: _ad(cap: 1000, spent: 250), impressions: 250, taps: 3)
        .impressionsLeft, 750);
    expect(AdPerformance(ad: _ad(cap: 1000, spent: 1400), impressions: 1400, taps: 3)
        .impressionsLeft, 0);
    expect(AdPerformance(ad: _ad(), impressions: 10, taps: 1).impressionsLeft,
        isNull,
        reason: 'no cap means no number to show');
  });

  test('the period comes from the documents, not from what was sold', () {
    final DateTime first = DateTime(2026, 12, 10, 9);
    final DateTime last = DateTime(2026, 12, 12, 20);
    final AdPerformance p = AdPerformance(
        ad: _ad(), impressions: 30, taps: 2, firstAt: first, lastAt: last);
    expect(p.periodLabel, contains('10'));
    expect(p.periodLabel, contains('12'));
    expect(p.periodLabel, contains('—'));
  });

  test('the portfolio adds up and names the ad to copy', () {
    final AdPortfolio portfolio = AdPortfolio(rows: <AdPerformance>[
      AdPerformance(ad: _ad(), impressions: 100, taps: 1),
      AdPerformance(ad: _ad(), impressions: 50, taps: 5),
    ]);
    expect(portfolio.impressions, 150);
    expect(portfolio.taps, 6);
    expect(portfolio.ctrPercent, 4);
    expect(portfolio.best?.taps, 5,
        reason: 'the one that made people act is the one to copy');
    expect(portfolio.verdict, contains('150'));
  });
}
