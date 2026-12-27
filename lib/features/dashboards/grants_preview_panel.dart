import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/admin_dashboard.dart';
import '../../util/format.dart';
import 'provider_list_screen.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/surface_card.dart';

/// What the providers of each type have actually been given.
///
/// The switches are per provider; this is the glance that saves reading them.
/// For every shared capability it says whether all the providers of that type
/// have it, some of them, or none - so "the coaches can set a photo" is a fact
/// on the screen rather than something the owner has to reconstruct.
class GrantsPreviewPanel extends StatelessWidget {
  const GrantsPreviewPanel({
    super.key,
    required this.dashboard,
    required this.api,
  });

  final AdminDashboard dashboard;
  final ApiClient api;

  /// The types that share the capability set. Supplements sell a catalogue and
  /// are not one of them.
  static const List<ProviderKind> kinds = <ProviderKind>[
    ProviderKind.gym,
    ProviderKind.coach,
    ProviderKind.nutritionist,
  ];

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('نظرة على الصلاحيات', style: AppText.h2(t, size: 16)),
          const SizedBox(height: 4),
          Text(
            'كل نوع مقدم وإيه اللي مفتوح له دلوقتي، من غير ما تفتح حد حد.',
            style: AppText.caption(t, size: 13),
          ),
          const SizedBox(height: AppSpace.md),
          for (final ProviderKind kind in kinds) ...<Widget>[
            _kindBlock(context, t, kind),
            if (kind != kinds.last) Divider(height: 20, color: t.border),
          ],
        ],
      ),
    );
  }

  Widget _kindBlock(BuildContext context, AppTokens t, ProviderKind kind) {
    final List<ManagedProvider> ofKind = dashboard.providers
        .where((ManagedProvider p) => p.kind == kind)
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(kindTitle(kind), style: AppText.label(t, size: 13.5)),
            const Spacer(),
            Text(
              ofKind.isEmpty
                  ? 'مفيش مقدمين'
                  : countLabel(ofKind.length, 'مقدمين', 'مقدم', 'مقدمين'),
              style: AppText.caption(t, size: 13).copyWith(color: t.textMuted),
            ),
          ],
        ),
        if (ofKind.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final ProviderGrant g in sharedGrants)
                _coverageTag(context, t, g, ofKind),
            ],
          ),
        ],
      ],
    );
  }

  Widget _coverageTag(BuildContext context, AppTokens t, ProviderGrant grant,
      List<ManagedProvider> ofKind) {
    final int withIt =
        ofKind.where((ManagedProvider p) => p.grantOn(grant.key)).length;
    final bool all = withIt == ofKind.length;
    final bool none = withIt == 0;
    final String coverage = all
        ? 'الكل'
        : none
            ? 'مقفول'
            : '$withIt من ${ofKind.length}';
    return InkWell(
      key: Key('grant-coverage-${grant.key}-${ofKind.first.kind.name}'),
      borderRadius: AppRadius.pillAll,
      // The glance is a door, not a dead label: a capability the owner wants to
      // change opens the providers of that kind, where each one has its switch.
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext _) =>
              ProviderListScreen(api: this.api, kind: ofKind.first.kind),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: none ? t.surface : t.tint,
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: none ? t.border : t.action),
        ),
        child: Text(
          '${grant.label} · $coverage',
          style: AppText.caption(t, size: 13).copyWith(
            color: none ? t.textMuted : t.text,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
