// The platform's ads, one sub-section per placement.
//
// Every ad here is the platform's own: a gym pays for the placement, the admin
// writes and pauses it. Pausing keeps the record, because the impressions it
// earned are still a true record of what was sold.

import 'package:flutter/material.dart';

import '../../data/ads/ads_admin_store.dart';
import '../../data/api_client.dart';
import '../../models/ad.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import 'ad_composer_screen.dart';
import 'ads_preview_screen.dart';

class AdminAdsScreen extends StatefulWidget {
  const AdminAdsScreen({super.key, required this.store, this.api});

  final AdsAdminStore store;

  /// The gym list the composer offers as the ad's owner.
  final ApiClient? api;

  @override
  State<AdminAdsScreen> createState() => _AdminAdsScreenState();
}

class _AdminAdsScreenState extends State<AdminAdsScreen> {
  late final Stream<List<SponsoredAd>> _ads = widget.store.watchAds();

  Future<void> _openComposer(AdPlacement placement) async {
    final bool? made = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext _) => AdComposerScreen(
          store: widget.store,
          placement: placement,
          api: widget.api,
        ),
      ),
    );
    if (made == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('الإعلان اتحفظ وشغال. أول ما حد يفتح الرئيسية هيشوفه '
              'في «${placement.label}».'),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  void _openPreview(List<SponsoredAd> ads) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => AdsPreviewScreen(ads: ads),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: StreamBuilder<List<SponsoredAd>>(
          stream: _ads,
          builder: (BuildContext context,
              AsyncSnapshot<List<SponsoredAd>> snap) {
            final List<SponsoredAd> all = snap.data ?? const <SponsoredAd>[];
            final DateTime now = DateTime.now();
            return ListView(
              padding: const EdgeInsets.only(bottom: AppSpace.xxl),
              children: <Widget>[
                ScreenHeader(
                  title: 'الإعلانات',
                  subtitle: 'كل إعلان في مكانه، والسعر اللي عليه',
                  trailing: TextButton(
                    key: const Key('ads-preview'),
                    onPressed:
                        all.isEmpty ? null : () => _openPreview(all),
                    child: const Text('معاينة'),
                  ),
                ),
                for (final AdPlacement p in AdPlacement.values) ...<Widget>[
                  _placementHeader(t, p, all, now),
                  ...all
                      .where((SponsoredAd a) => a.placement == p)
                      .map((SponsoredAd a) => _row(t, a, now)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, 4, AppSpace.lg, AppSpace.lg),
                    child: AppButton(
                      key: Key('ad-add-${p.name}'),
                      label: 'إعلان جديد في ${p.label}',
                      tone: AppButtonTone.outline,
                      height: 44,
                      onPressed: () => _openComposer(p),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _placementHeader(
      AppTokens t, AdPlacement p, List<SponsoredAd> all, DateTime now) {
    final int live = all
        .where((SponsoredAd a) => a.placement == p && a.showTo(now: now))
        .length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(p.label, style: AppText.title(t, size: 16)),
          ),
          Text(live == 0 ? 'مفيش إعلان شغال' : '$live شغال',
              style: AppText.meta(t, size: 13)),
        ],
      ),
    );
  }

  Widget _row(AppTokens t, SponsoredAd a, DateTime now) {
    final bool live = a.showTo(now: now);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, 8),
      child: SurfaceCard(
        key: Key('ad-row-${a.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(a.headline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label(t, size: 14)),
                ),
                const SizedBox(width: 8),
                Tag(
                  label: live ? 'شغال' : (a.active ? 'خلص' : 'موقوف'),
                  tone: live
                      ? TagTone.action
                      : (a.active ? TagTone.neutral : TagTone.danger),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(a.offer,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption(t, size: 13)),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                if (a.priceNew != null)
                  Text(
                    a.priceOld == null
                        ? '${a.priceNew} ج.م'
                        : '${a.priceNew} ج.م · قبلها ${a.priceOld}',
                    style: AppText.meta(t, size: 13),
                  ),
                const Spacer(),
                FutureBuilder<int>(
                  future: widget.store.impressionCount(a.id),
                  builder: (BuildContext context, AsyncSnapshot<int> s) {
                    final int n = s.data ?? 0;
                    return Text('$n ظهور',
                        style: AppText.meta(t, size: 13));
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                if (a.active)
                  TextButton(
                    key: Key('ad-pause-${a.id}'),
                    onPressed: () => widget.store.pause(a.id),
                    child: Text('وقّف',
                        style: AppText.caption(t, size: 13)
                            .copyWith(color: t.danger)),
                  )
                else
                  TextButton(
                    key: Key('ad-resume-${a.id}'),
                    onPressed: () => widget.store.resume(a.id),
                    child: Text('شغّله تاني',
                        style: AppText.caption(t, size: 13)
                            .copyWith(color: t.action)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
