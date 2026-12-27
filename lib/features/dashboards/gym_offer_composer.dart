import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym_offer.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';

/// Writing one offer: its name and the terms in the gym's own words.
class GymOfferComposerSheet extends StatefulWidget {
  const GymOfferComposerSheet({
    required this.api,
    required this.providerId,
    required this.pricesEnabled,
    required this.durationEnabled,
  });

  final ApiClient api;
  final String providerId;
  final bool pricesEnabled;
  final bool durationEnabled;

  @override
  State<GymOfferComposerSheet> createState() => GymOfferComposerSheetState();
}

class GymOfferComposerSheetState extends State<GymOfferComposerSheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _terms = TextEditingController();
  final TextEditingController _before = TextEditingController();
  final TextEditingController _after = TextEditingController();
  final TextEditingController _duration = TextEditingController();
  OfferDurationUnit _unit = OfferDurationUnit.days;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _terms.dispose();
    _before.dispose();
    _after.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.createProviderOffer(
        providerId: widget.providerId,
        title: _title.text,
        subtitle: _terms.text,
        priceBefore: int.tryParse(_before.text.trim()) ?? 0,
        priceAfter: int.tryParse(_after.text.trim()) ?? 0,
        durationValue: int.tryParse(_duration.text.trim()) ?? 0,
        durationUnit: _unit,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on Exception catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e is ProfileFailure ? e.message : '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.lg),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('عرض جديد', style: AppText.h2(t, size: 18)),
            const SizedBox(height: 6),
            Text(
              'العرض ده بتاعك انت. اكتب اسمه والشروط زي ما تحب تظهر للاعبين.',
              style: AppText.caption(t, size: 13),
            ),
            const SizedBox(height: AppSpace.md),
            AppTextField(
              key: const Key('gym-offer-title'),
              controller: _title,
              label: 'اسم العرض',
              hint: 'أسبوع مجاني للطرفين',
            ),
            const SizedBox(height: AppSpace.md),
            AppTextField(
              key: const Key('gym-offer-terms'),
              controller: _terms,
              label: 'الشروط',
              hint: 'اعزم صاحبك واتدربوا أسبوع.',
              maxLines: 3,
            ),
            if (widget.pricesEnabled) ...<Widget>[
              const SizedBox(height: AppSpace.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      key: const Key('gym-offer-price-before'),
                      controller: _before,
                      label: 'السعر قبل الخصم',
                      hint: '2000',
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: AppTextField(
                      key: const Key('gym-offer-price-after'),
                      controller: _after,
                      label: 'بعد الخصم',
                      hint: '1500',
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
            ],
            if (widget.durationEnabled) ...<Widget>[
              const SizedBox(height: AppSpace.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      key: const Key('gym-offer-duration'),
                      controller: _duration,
                      label: 'مدة العرض',
                      hint: '7',
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  for (final OfferDurationUnit unit in OfferDurationUnit.values)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        key: Key('gym-offer-unit-${unit.name}'),
                        label: Text(unit.label),
                        selected: _unit == unit,
                        // The palette's own colours: the default chip paints
                        // an amber selection that belongs to no other screen.
                        backgroundColor: t.surface,
                        selectedColor: t.tint,
                        checkmarkColor: t.action,
                        labelStyle: AppText.caption(t, size: 13).copyWith(
                          color: t.text,
                          fontWeight: FontWeight.w600,
                        ),
                        side: BorderSide(
                            color: _unit == unit ? t.action : t.border),
                        onSelected: (_) => setState(() => _unit = unit),
                      ),
                    ),
                ],
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!,
                    style: AppText.caption(t, size: 13)
                        .copyWith(color: t.danger)),
              ),
            const SizedBox(height: AppSpace.lg),
            AppButton(
              key: const Key('gym-offer-save'),
              label: _saving ? 'بيتحفظ…' : 'احفظ العرض',
              arrow: false,
              height: 46,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
