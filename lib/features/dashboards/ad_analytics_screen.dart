import 'package:flutter/material.dart';

import '../../data/ads/ads_analytics.dart';
import '../../data/ads/ads_repository.dart';
import '../../models/ad.dart';
import '../../models/ad_performance.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// What the person paying for an ad sees about it.
///
/// Four numbers and a sentence per ad. The numbers are counts of documents the
/// app wrote: a view when the card came on screen, a tap when someone opened
/// it. The period is the window those documents cover, printed beside them, so
/// no figure on this screen is read without knowing what it is over.
class AdAnalyticsScreen extends StatefulWidget {
  const AdAnalyticsScreen({
    super.key,
    required this.providerId,
    this.load,
    this.fixture = false,
  });

  /// The advertiser: the gym, coach, nutritionist or company the ads belong to.
  final String providerId;

  /// The loader. Defaults to the database; a preview or a test passes its own
  /// so the screen can be looked at without writing anything.
  final Future<AdPortfolio> Function()? load;

  /// True only in a preview or a test: the numbers are made up for the shot,
  /// and the screen says so.
  final bool fixture;

  @override
  State<AdAnalyticsScreen> createState() => _AdAnalyticsScreenState();
}

class _AdAnalyticsScreenState extends State<AdAnalyticsScreen> {
  late Future<AdPortfolio> _rows = (widget.load ?? _fromDatabase)();

  Future<AdPortfolio> _fromDatabase() async {
    final AdsRepository ads = AdsRepository();
    final List<SponsoredAd> all = await ads.watchAds().first;
    final List<SponsoredAd> mine = all
        .where((SponsoredAd a) => a.gymId == widget.providerId)
        .toList(growable: false);
    final AdsAnalytics analytics = AdsAnalytics();
    return AdPortfolio(rows: await analytics.forAds(mine));
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: FutureBuilder<AdPortfolio>(
          future: _rows,
          builder:
              (BuildContext context, AsyncSnapshot<AdPortfolio> snap) {
            final AdPortfolio? rows = snap.data;
            return ListView(
              children: <Widget>[
                ScreenHeader(
                  title: 'تحليلات إعلاناتي',
                  subtitle: rows == null || rows.periodLabel.isEmpty
                      ? 'أرقام إعلاناتك من اللي حصل فعلًا'
                      : 'من ${rows.periodLabel}',
                ),
                if (snap.hasError)
                  _box(SurfaceCard(
                    child: Text(
                        'مقدرناش نقرا الأرقام دلوقتي. جرّب تاني بعد شوية.',
                        style: AppText.body(t)),
                  ))
                else if (rows == null)
                  Center(child: CircularProgressIndicator(color: t.action))
                else if (rows.isEmpty)
                  _box(SurfaceCard(
                    child: Text(
                      'مفيش إعلانات على حسابك لسه. أول ما تعمل إعلان، '
                      'هتلاقي هنا مين شاهده ومين داس عليه.',
                      key: const Key('ad-analytics-empty'),
                      style: AppText.body(t),
                    ),
                  ))
                else ...<Widget>[
                  if (widget.fixture)
                    _box(const Tag(
                        label: 'بيانات تجريبية',
                        tone: TagTone.neutral)),
                  _box(_totals(t, rows)),
                  const SectionHeader(title: 'إعلان إعلان'),
                  for (final AdPerformance p in rows.rows)
                    _box(_adCard(t, p)),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _box(Widget child) =>
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: child);

  /// The four numbers, and the set's own sentence under them.
  Widget _totals(AppTokens t, AdPortfolio rows) => SurfaceCard(
        key: const Key('ad-analytics-totals'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: _figure(t, 'شاهده',
                      '${rows.impressions}', GymIcons.chart,
                      keyName: 'ad-total-views'),
                ),
                Expanded(
                  child: _figure(t, 'داس عليه', '${rows.taps}', GymIcons.ticket,
                      keyName: 'ad-total-taps'),
                ),
                Expanded(
                  child: _figure(
                      t,
                      'نسبة الدوس',
                      rows.ctrPercent == null ? '—' : '${rows.ctrPercent}%',
                      GymIcons.chart,
                      keyName: 'ad-total-ctr'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(rows.verdict,
                key: const Key('ad-analytics-verdict'),
                style: AppText.body(t, size: 13)),
          ],
        ),
      );

  Widget _figure(AppTokens t, String label, String value, GymIconData icon,
          {required String keyName}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GymIcon(icon, size: 16, color: t.textMuted),
          const SizedBox(height: 4),
          Text(value,
              key: Key(keyName),
              style: AppText.h2(t, size: 20)),
          Text(label, style: AppText.meta(t, size: 13)),
        ],
      );

  /// One ad: its numbers, the window they cover, what is left of its budget,
  /// and the sentence.
  Widget _adCard(AppTokens t, AdPerformance p) => SurfaceCard(
        key: Key('ad-analytics-${p.adId}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(p.ad.headline,
                      style: AppText.h2(t, size: 15)),
                ),
                Tag(
                    label: p.ad.placement.label,
                    tone: TagTone.neutral),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'شاهده ${p.impressions} · داس عليه ${p.taps}'
              '${p.ctrPercent == null ? '' : ' · ${p.ctrPercent}%'}',
              key: Key('ad-figures-${p.adId}'),
              style: AppText.meta(t, size: 13),
            ),
            // The window the numbers cover, on the screen and not only in the
            // model: a count without its period is a number he will misread.
            if (p.periodLabel.isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              Text('من ${p.periodLabel}',
                  key: Key('ad-period-${p.adId}'),
                  style: AppText.meta(t, size: 13)),
            ],
            if (p.hasBudgetCap) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                'فاضل من ميزانيته ${p.impressionsLeft} من ${p.ad.impressionsCap} ظهور',
                key: Key('ad-budget-${p.adId}'),
                style: AppText.meta(t, size: 13),
              ),
            ],
            const SizedBox(height: 8),
            Text(p.verdict,
                key: Key('ad-verdict-${p.adId}'),
                style: AppText.body(t, size: 12.5)),
          ],
        ),
      );
}
