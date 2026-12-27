// What the member will see, played back before it is published.
//
// Every placement is here with every ad it holds, each ad for its own rotation
// duration, exactly as the member home runs them. The admin can watch a
// carousel turn before deciding it is right.

import 'package:flutter/material.dart';

import '../../models/ad.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/screen_header.dart';
import '../home/customer_home_screen.dart' show AdSlot;

class AdsPreviewScreen extends StatelessWidget {
  const AdsPreviewScreen({super.key, required this.ads});

  final List<SponsoredAd> ads;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final DateTime now = DateTime.now();
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.xxl),
          children: <Widget>[
            const ScreenHeader(
              title: 'معاينة',
              subtitle: 'زي ما العضو هيشوفها، كل إعلان بوقته',
            ),
            for (final AdPlacement p in AdPlacement.values) ...<Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, AppSpace.lg, AppSpace.lg, 4),
                child: Text(p.label, style: AppText.title(t, size: 15)),
              ),
              if (ads.where((SponsoredAd a) => a.placement == p).isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: Text('مفيش إعلان هنا.',
                      style: AppText.meta(t, size: 13)),
                )
              else
                AdSlot(
                  key: Key('preview-${p.name}'),
                  ads: ads
                      .where((SponsoredAd a) =>
                          a.placement == p && a.showTo(now: now))
                      .toList(),
                  onOpenGym: (String _) {},
                  onOpenCoach: (String _) {},
                ),
            ],
          ],
        ),
      ),
    );
  }
}
