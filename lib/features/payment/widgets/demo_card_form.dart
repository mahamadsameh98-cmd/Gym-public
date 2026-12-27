import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../theme/app_theme.dart';
import '../../../theme/gym_icons.dart';
import '../../../theme/tokens.dart';
import '../../../widgets/app_field.dart';

/// The fake card form.
///
/// Nothing here is real: the numbers never leave this widget, nothing is
/// stored, and the data layer only ever receives the last four digits for the
/// receipt line. It exists so the checkout looks and feels like the real one
/// before a payment provider is connected.
class DemoCardForm extends StatelessWidget {
  const DemoCardForm({
    super.key,
    required this.number,
    required this.holder,
    required this.expiry,
    required this.cvv,
  });

  final TextEditingController number;
  final TextEditingController holder;
  final TextEditingController expiry;
  final TextEditingController cvv;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Column(
      children: <Widget>[
        _field(
          t,
          controller: number,
          label: 'رقم الكارت',
          hint: '4242 4242 4242 4242',
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(16),
          ],
          validator: (String? value) {
            final String digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
            if (digits.length != 16) {
              return 'رقم الكارت لازم 16 رقم';
            }
            return null;
          },
        ),
        const SizedBox(height: 10),
        _field(
          t,
          controller: holder,
          label: 'الاسم على الكارت',
          hint: 'محمد سامح',
          textCapitalization: TextCapitalization.words,
          validator: (String? value) =>
              (value ?? '').trim().isEmpty ? 'اكتب الاسم' : null,
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: _field(
                t,
                controller: expiry,
                label: 'تاريخ الانتهاء',
                hint: '12/28',
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9/]')),
                  LengthLimitingTextInputFormatter(5),
                ],
                validator: (String? value) {
                  final String text = (value ?? '').trim();
                  if (!RegExp(r'^(0[1-9]|1[0-2])/\d{2}$').hasMatch(text)) {
                    return 'MM/YY';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _field(
                t,
                controller: cvv,
                label: 'CVV',
                hint: '123',
                keyboardType: TextInputType.number,
                obscure: true,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                validator: (String? value) {
                  final String digits = (value ?? '').trim();
                  if (digits.length < 3) {
                    return '3 أرقام';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            GymIcon(GymIcons.lock, size: 13, color: t.textMuted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'الكارت مش بيتحفظ ولا بيتشحن. البيانات بتتمسح بعد الاشتراك.',
                style: AppText.meta(t, size: 13),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _field(
    AppTokens t, {
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool obscure = false,
  }) {
    return AppTextField(
      controller: controller,
      label: label,
      hint: hint,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      textCapitalization: textCapitalization,
      obscure: obscure,
    );
  }
}
