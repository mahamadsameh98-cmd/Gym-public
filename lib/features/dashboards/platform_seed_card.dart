import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/catalogue/catalogue_seed.dart';
import '../../models/mock_source.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/surface_card.dart';

/// The platform owner's one button that moves the catalogue into the database.
///
/// Reachable only from the admin panel, and allowed by the rules only for the
/// admin: a provider who tries to create a document that says it is seed is
/// refused. It is idempotent, so tapping twice is the same as tapping once.
///
/// It says what it did and what it could not do. The gyms we wrote have no
/// coordinates, so the map stays empty until a real provider sets his own place
/// — a pin we invented would be a place that does not exist.
class PlatformSeedCard extends StatefulWidget {
  const PlatformSeedCard({super.key, required this.api, this.seed});

  final ApiClient api;

  /// Injected in tests and previews; in the app it is built from the bundled
  /// catalogue.
  final CatalogueSeed? seed;

  @override
  State<PlatformSeedCard> createState() => _PlatformSeedCardState();
}

class _PlatformSeedCardState extends State<PlatformSeedCard> {
  bool _busy = false;
  CatalogueSeedReport? _report;
  String? _error;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final CatalogueSeedReport report =
          await (widget.seed ?? CatalogueSeed(source: mockCatalogueSource()))
              .run();
      if (mounted) {
        setState(() => _report = report);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = '$e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('زرع الكتالوج في قاعدة البيانات',
                style: AppText.label(t, size: 14)),
            const SizedBox(height: 6),
            Text(
              'الجيمات والمدربين والفروع اللي في التطبيق بيتكتبوا مرة واحدة كوثائق '
              'معلّمة إنها مزروعة. الزر تاني مش بيغيّر حاجة.',
              style: AppText.caption(t, size: 13),
            ),
            const SizedBox(height: 10),
            AppButton(
              key: const Key('admin-seed-catalogue'),
              label: 'ازرع الكتالوج',
              arrow: false,
              busy: _busy,
              onPressed: _busy ? null : _run,
            ),
            if (_report != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(_report!.sentence,
                  key: const Key('admin-seed-report'),
                  style: AppText.body(t, size: 13)),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text('مقدرناش نزرع: $_error',
                  key: const Key('admin-seed-error'),
                  style: AppText.caption(t, size: 13).copyWith(color: t.danger)),
            ],
          ],
        ),
      ),
    );
  }
}
