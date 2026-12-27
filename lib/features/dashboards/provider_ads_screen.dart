import 'package:flutter/material.dart';

import '../../data/gym_ad_store.dart';
import '../dashboards/gym_ads_tab.dart';

/// A provider's own ads, on their own page.
///
/// The composer, the list and the store are the gym's: one record type for
/// every provider that may run ads, so a supplements provider writes the same
/// ad a gym writes and the owner's switch gates both the same way. Only the
/// noun changes, because a supplements provider has no gym page.
class ProviderAdsScreen extends StatelessWidget {
  const ProviderAdsScreen({
    super.key,
    required this.providerId,
    required this.enabled,
    required this.surfaceNoun,
    this.store,
  });

  final String providerId;
  final bool enabled;

  /// What the provider's page is called in the copy: «جيمك», «صفحتك».
  final String surfaceNoun;

  final GymAdStore? store;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إعلاناتك')),
      body: GymAdsTab(
        gymId: providerId,
        enabled: enabled,
        surfaceNoun: surfaceNoun,
        store: store,
      ),
    );
  }
}
