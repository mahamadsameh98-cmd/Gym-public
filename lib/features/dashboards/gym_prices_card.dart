import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/plan.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The gym's own day and month prices, edited where the gym sees them.
///
/// Every plan the member picks is priced from these two numbers, so the card
/// shows them as the member's plans show them and says plainly when the
/// platform owner has not opened the prices capability.
class GymPricesCard extends StatefulWidget {
  const GymPricesCard({
    super.key,
    required this.api,
    required this.gymId,
    required this.enabled,
  });

  final ApiClient api;
  final String gymId;
  final bool enabled;

  @override
  State<GymPricesCard> createState() => _GymPricesCardState();
}

class _GymPricesCardState extends State<GymPricesCard> {
  final TextEditingController _day = TextEditingController();
  final TextEditingController _month = TextEditingController();
  bool _ready = false;
  bool _busy = false;
  String? _message;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _day.dispose();
    _month.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final GymPrices prices = await widget.api.gymPrices(widget.gymId);
      if (!mounted) {
        return;
      }
      setState(() {
        _day.text = '${prices.dayPrice}';
        _month.text = '${prices.monthPrice}';
        _ready = true;
      });
    } on Object {
      if (mounted) {
        setState(() => _ready = true);
      }
    }
  }

  Future<void> _save() async {
    if (_busy) {
      return;
    }
    final int? day = int.tryParse(_day.text.trim());
    final int? month = int.tryParse(_month.text.trim());
    if (day == null || month == null) {
      setState(() {
        _error = 'الأسعار أرقام صحيحة، من غير حروف.';
        _message = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final GymPrices saved = await widget.api
          .setGymPrices(gymId: widget.gymId, dayPrice: day, monthPrice: month);
      if (!mounted) {
        return;
      }
      setState(() {
        _message = 'الأسعار اتسجلت: اليوم ${egp(saved.dayPrice)}، '
            'والشهر ${egp(saved.monthPrice)}. الخطط للاعبين بتتحسب منهم.';
        _day.text = '${saved.dayPrice}';
        _month.text = '${saved.monthPrice}';
      });
    } on ProfileFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } on Object {
      if (mounted) {
        setState(() => _error = 'مقدرناش نحفظ الأسعار.');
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
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text('الخطط والأسعار', style: AppText.h2(t, size: 16)),
              ),
              Tag(
                label: widget.enabled ? 'مفتوح' : 'مقفول',
                tone: widget.enabled ? TagTone.action : TagTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            widget.enabled
                ? 'سعر اليوم وسعر الشهر بتوعك. كل خطط اللاعبين بتتحسب من الرقمين دول.'
                : 'الإدارة اللي بتفتح خانة الأسعار للجيم. الخانة مقفولة دلوقتي.',
            style: AppText.caption(t, size: 13),
          ),
          if (widget.enabled && _ready) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppTextField(
                    key: const Key('gym-price-day'),
                    controller: _day,
                    label: 'سعر اليوم',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: AppTextField(
                    key: const Key('gym-price-month'),
                    controller: _month,
                    label: 'سعر الشهر',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            AppButton(
              key: const Key('gym-price-save'),
              label: 'احفظ الأسعار',
              tone: AppButtonTone.outline,
              busy: _busy,
              onPressed: _save,
            ),
          ],
          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Text(_error!,
                style: AppText.caption(t, size: 13).copyWith(color: t.accent)),
          ],
          if (_message != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Text(_message!, style: AppText.caption(t, size: 13)),
          ],
        ],
      ),
    );
  }
}
