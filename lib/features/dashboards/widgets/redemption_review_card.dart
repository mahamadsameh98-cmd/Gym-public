import 'package:flutter/material.dart';

import '../../../data/api_client.dart';
import '../../../models/redemption_request.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../../util/format.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_field.dart';
import '../../../widgets/surface_card.dart';

/// The owner's side: each gym's ask, with the gym, the star count, and the one
/// thing only the platform writes, the Premium days.
class RedemptionReviewCard extends StatefulWidget {
  const RedemptionReviewCard({super.key, required this.api});

  final ApiClient api;

  @override
  State<RedemptionReviewCard> createState() => _RedemptionReviewCardState();
}

class _RedemptionReviewCardState extends State<RedemptionReviewCard> {
  late Future<List<RedemptionRequest>> _rows = widget.api.redemptionRequests();
  final Map<String, TextEditingController> _days =
      <String, TextEditingController>{};
  String _error = '';

  Future<void> _approve(RedemptionRequest r) async {
    final int days =
        int.tryParse((_days[r.id]?.text ?? '').trim()) ?? 0;
    if (days <= 0) {
      setState(() => _error = 'اكتب عدد أيام Premium قبل الموافقة.');
      return;
    }
    try {
      await widget.api.approveRedemption(requestId: r.id, premiumDays: days);
      if (mounted) {
        setState(() {
          _error = '';
          _rows = widget.api.redemptionRequests();
        });
      }
    } on StateError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<List<RedemptionRequest>>(
      future: _rows,
      builder: (BuildContext context,
          AsyncSnapshot<List<RedemptionRequest>> snap) {
        final List<RedemptionRequest>? rows = snap.data;
        if (rows == null) {
          return const SizedBox.shrink();
        }
        final List<RedemptionRequest> pending = <RedemptionRequest>[
          for (final RedemptionRequest r in rows)
            if (r.status == RedemptionStatus.pending) r,
        ];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (pending.isEmpty)
                  Text('مفيش طلبات تحويل مستنية.',
                      key: const Key('redemption-none'),
                      style: AppText.meta(t, size: 13))
                else
                  for (final RedemptionRequest r in pending) ...<Widget>[
                    Text('${r.gymName} · ${r.stars} نجمة ذهبية',
                        key: Key('redemption-ask-${r.id}'),
                        style: AppText.label(t, size: 13.5)),
                    Text(fullDate(r.requestedAt),
                        style: AppText.meta(t, size: 13)),
                    const SizedBox(height: 8),
                    AppTextField(
                      key: Key('redemption-days-${r.id}'),
                      controller: _days.putIfAbsent(
                          r.id, () => TextEditingController()),
                      label: 'أيام Premium',
                      hint: 'بتحددها المنصة',
                    ),
                    const SizedBox(height: 8),
                    AppButton(
                      key: Key('redemption-approve-${r.id}'),
                      label: 'وافق',
                      arrow: false,
                      expand: false,
                      onPressed: () => _approve(r),
                    ),
                    Divider(height: 22, color: t.border),
                  ],
                if (_error.isNotEmpty)
                  Text(_error,
                      key: const Key('redemption-review-error'),
                      style:
                          AppText.meta(t, size: 13).copyWith(color: t.danger)),
              ],
            ),
          ),
        );
      },
    );
  }
}
