import 'package:flutter/material.dart';

import '../../../data/api_client.dart';
import '../../../models/money.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../../util/format.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/surface_card.dart';
import '../platform_fee_settings_screen.dart';

/// What the platform takes against what providers received, from the charges
/// it actually recorded, plus the way into the commission settings.
///
/// The figures come from the split each charge kept, not from re-applying
/// today's rate to old money: a booking paid under an older commission keeps
/// the split it was charged with.
class PlatformCutCard extends StatefulWidget {
  const PlatformCutCard({super.key, required this.api});

  final ApiClient api;

  @override
  State<PlatformCutCard> createState() => _PlatformCutCardState();
}

class _PlatformCutCardState extends State<PlatformCutCard> {
  late Future<List<Object>> _data = _load();

  Future<List<Object>> _load() async {
    final PlatformFees fees = await widget.api.platformFees();
    final PlatformEarnings earnings = await widget.api.platformEarnings();
    return <Object>[fees, earnings];
  }

  void _reload() {
    setState(() {
      _data = _load();
    });
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            PlatformFeeSettingsScreen(api: widget.api),
      ),
    );
    _reload();
  }

  String _rateLine(PlatformFees fees) {
    final bool fixed = fees.commissionFixed > 0;
    final bool percent = fees.commissionPercent > 0;
    final String amount = egp(fees.commissionFixed);
    final String rate = '${fees.commissionPercent.toStringAsFixed(
      fees.commissionPercent == fees.commissionPercent.roundToDouble() ? 0 : 2,
    )}%';
    if (fixed && percent) {
      return '$amount + $rate على كل دفعة';
    }
    if (fixed) {
      return '$amount على كل دفعة';
    }
    if (percent) {
      return '$rate على كل دفعة';
    }
    return 'مفيش عمولة';
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<List<Object>>(
      future: _data,
      builder: (BuildContext context, AsyncSnapshot<List<Object>> snap) {
        final List<Object>? data = snap.data;
        if (data == null) {
          return const SizedBox.shrink();
        }
        final PlatformFees fees = data[0] as PlatformFees;
        final PlatformEarnings earnings = data[1] as PlatformEarnings;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _rateLine(fees),
                        key: const Key('platform-fee-rate'),
                        style: AppText.label(t, size: 13.5),
                      ),
                    ),
                    if (fees.illustrative && !fees.isConfigured)
                      Text(
                        'مثال توضيحي',
                        key: const Key('platform-fee-illustrative'),
                        style: AppText.meta(t, size: 13)
                            .copyWith(color: t.accentInk),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (earnings.charges == 0)
                  Text(
                    'لسه مفيش دفعة اتخصمت، فمفيش حاجة تتحسب عليها.',
                    key: const Key('platform-cut-empty'),
                    style: AppText.meta(t, size: 13),
                  )
                else ...<Widget>[
                  KeyValueRow(
                    label: 'اتحصّل عبر المنصة',
                    value: egp(earnings.gross),
                  ),
                  KeyValueRow(
                    label: 'نصيب المنصة',
                    value: egp(earnings.commission),
                    emphasise: true,
                  ),
                  KeyValueRow(
                    label: 'اللي وصل للمقدمين',
                    value: egp(earnings.providerShare),
                  ),
                  KeyValueRow(
                    label: 'مصاريف الدفع',
                    value: egp(earnings.gatewayFee),
                  ),
                ],
                const SizedBox(height: 12),
                AppButton(
                  label: 'تعديل العمولة',
                  arrow: false,
                  expand: false,
                  onPressed: _openSettings,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
