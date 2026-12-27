import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_client.dart';
import '../../data/applications/applications_store.dart';
import '../../models/admin_dashboard.dart';
import '../../models/application_fields.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/maps_link.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// Reading one applicant's papers. Approving is what creates the provider
/// account; until then nothing about them is visible to members.
class ProviderReviewScreen extends StatefulWidget {
  const ProviderReviewScreen({
    super.key,
    required this.api,
    required this.application,
    this.store,
  });

  final ApiClient api;
  final ProviderApplication application;

  /// Handed in by the queue; in the app it is the Firestore store once
  /// Firebase is up, so approving is a document update rather than a demo
  /// decision that a restart forgets.
  final ApplicationsStore? store;

  @override
  State<ProviderReviewScreen> createState() => _ProviderReviewScreenState();
}

class _ProviderReviewScreenState extends State<ProviderReviewScreen> {
  bool _busy = false;
  late final ApplicationsStore _store =
      widget.store ?? ApplicationsStore.forApp(widget.api);

  Future<void> _decide(bool approve) async {
    setState(() => _busy = true);
    // The store decides: the database when the app is talking to it, the demo
    // client otherwise. Approval is what opens the applicant's door either way.
    await _store.decide(widget.application.id, approve: approve);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final ProviderApplication a = widget.application;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            ScreenHeader(title: a.name, subtitle: a.kind.label),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text('الطلب', style: AppText.h2(t, size: 16)),
                        const Spacer(),
                        const Tag(label: 'مستني', tone: TagTone.neutral),
                      ],
                    ),
                    const SizedBox(height: AppSpace.sm),
                    KeyValueRow(label: 'النوع', value: a.kind.label),
                    KeyValueRow(label: 'المنطقة', value: a.area),
                    KeyValueRow(label: 'اتقدم', value: a.submitted),
                    KeyValueRow(
                      label: 'نقطة الفرع',
                      value: a.hasPin
                          ? '${a.lat!.toStringAsFixed(4)}, '
                              '${a.lng!.toStringAsFixed(4)}'
                          : 'مفيش إحداثيات',
                    ),
                    if (a.hasPin)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: InkWell(
                          onTap: () async => launchUrl(
                            coordinatesMapsUri(a.lat!, a.lng!),
                            mode: LaunchMode.externalApplication,
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(Icons.map_outlined,
                                  size: 16, color: t.action),
                              const SizedBox(width: 6),
                              Text('راجع النقطة على الخريطة',
                                  style: AppText.label(t, size: 13)
                                      .copyWith(color: t.action)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // What he was asked, in the words he was asked in: a trainer's
            // specialty is not a company's registration number, and the
            // reviewer reads the answers to the questions that kind gets.
            if (a.answers.isNotEmpty) ...<Widget>[
              const SectionHeader(title: 'إجابات الطلب'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: SurfaceCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: <Widget>[
                      for (final ApplicationField f
                          in ApplicationFields.forKind(a.kind))
                        if ((a.answers[f.key] ?? '').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.md,
                              vertical: AppSpace.sm,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                SizedBox(
                                  width: 130,
                                  child: Text(f.label,
                                      style: AppText.caption(t, size: 13)),
                                ),
                                Expanded(
                                  child: Text(a.answers[f.key]!,
                                      style: AppText.body(t, size: 13)),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
            const SectionHeader(title: 'الشهادات'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < a.certificates.length; i++) ...<Widget>[
                      if (i > 0) Divider(height: 1, color: t.border),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.md,
                          vertical: AppSpace.md,
                        ),
                        child: Row(
                          children: <Widget>[
                            GymIcon(
                              GymIcons.check,
                              size: 15,
                              color: t.action,
                            ),
                            const SizedBox(width: AppSpace.md),
                            Expanded(
                              child: Text(
                                a.certificates[i],
                                style: AppText.body(t, size: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.md,
                AppSpace.lg,
                0,
              ),
              child: Text(
                'لما توافق، الحساب بيتفتح على طول ويظهر للعضو في البحث. الرفض بيقفل الطلب من غير ما يتبعتله حاجة.',
                style: AppText.meta(t, size: 13),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.lg,
                AppSpace.lg,
                AppSpace.xxl,
              ),
              child: Column(
                children: <Widget>[
                  AppButton(
                    label: 'موافقة وتفعيل',
                    busy: _busy,
                    onPressed: () => _decide(true),
                  ),
                  const SizedBox(height: AppSpace.md),
                  AppButton(
                    label: 'رفض الطلب',
                    tone: AppButtonTone.ghost,
                    arrow: false,
                    onPressed: _busy ? null : () => _decide(false),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
