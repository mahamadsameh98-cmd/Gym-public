import 'package:flutter/material.dart';

import '../../../data/api_client.dart';
import '../../../models/redemption_request.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../../util/format.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_field.dart';
import '../../../widgets/surface_card.dart';

/// The gym's side: ask to turn the gold stars it holds into Premium days.
///
/// The gym states the stars and nothing else. The days come back from the
/// platform when it approves, and the card shows what each request became.
class RedemptionRequestCard extends StatefulWidget {
  const RedemptionRequestCard({super.key, required this.api, required this.gymId});

  final ApiClient api;
  final String gymId;

  @override
  State<RedemptionRequestCard> createState() => _RedemptionRequestCardState();
}

class _RedemptionRequestCardState extends State<RedemptionRequestCard> {
  final TextEditingController _stars = TextEditingController();
  late Future<List<RedemptionRequest>> _mine = _load();
  String _error = '';
  String _sent = '';

  Future<List<RedemptionRequest>> _load() async {
    final List<RedemptionRequest> all = await widget.api.redemptionRequests();
    return <RedemptionRequest>[
      for (final RedemptionRequest r in all)
        if (r.gymId == widget.gymId) r,
    ];
  }

  Future<void> _ask() async {
    final int stars = int.tryParse(_stars.text.trim()) ?? 0;
    if (stars <= 0) {
      setState(() => _error = 'اكتب عدد النجوم اللي عايز تحوّلها.');
      return;
    }
    try {
      await widget.api.requestPremiumRedemption(
          gymId: widget.gymId, stars: stars);
      if (!mounted) return;
      setState(() {
        _sent = 'الطلب وصل للمنصة. الأيام بتحددها المنصة.';
        _error = '';
        _stars.clear();
        _mine = _load();
      });
    } on ArgumentError catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'مش قادرين نبعت الطلب.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('حوّل نجومك الذهبية لأيام Premium.',
                style: AppText.label(t, size: 13.5)),
            const SizedBox(height: 4),
            Text('المنصة هي اللي بتحدد الأيام، إنت بتقول عندك كام نجمة.',
                style: AppText.meta(t, size: 13)),
            const SizedBox(height: 10),
            AppTextField(
              key: const Key('redemption-stars-field'),
              controller: _stars,
              label: 'عدد النجوم الذهبية',
              hint: 'مثال: 120',
            ),
            const SizedBox(height: 10),
            AppButton(
              key: const Key('redemption-request'),
              label: 'ابعت طلب التحويل',
              arrow: false,
              expand: false,
              onPressed: _ask,
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error,
                    key: const Key('redemption-error'),
                    style: AppText.meta(t, size: 13).copyWith(color: t.danger)),
              ),
            if (_sent.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_sent,
                    key: const Key('redemption-sent'),
                    style: AppText.meta(t, size: 13).copyWith(color: t.action)),
              ),
            FutureBuilder<List<RedemptionRequest>>(
              future: _mine,
              builder: (BuildContext context,
                  AsyncSnapshot<List<RedemptionRequest>> snap) {
                final List<RedemptionRequest>? rows = snap.data;
                if (rows == null || rows.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final RedemptionRequest r in rows) ...<Widget>[
                      Divider(height: 20, color: t.border),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${r.stars} نجمة · ${fullDate(r.requestedAt)}',
                              style: AppText.meta(t, size: 13),
                            ),
                          ),
                          Text(
                            r.status == RedemptionStatus.approved
                                ? '${r.premiumDays} يوم Premium'
                                : 'مستني المنصة',
                            key: Key('redemption-state-${r.id}'),
                            style: AppText.meta(t, size: 13).copyWith(
                                color: r.status == RedemptionStatus.approved
                                    ? t.action
                                    : t.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
