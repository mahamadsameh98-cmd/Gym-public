import 'package:flutter/material.dart';

import '../../data/auth/auth_scope.dart';
import '../../data/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';

/// «كود المالك»: the one place a device becomes the owner's.
///
/// It only exists in a build that was given a bootstrap code, and it is the
/// only writer of the owner record. Typing an address grants nothing.
class OwnerCodeScreen extends StatefulWidget {
  const OwnerCodeScreen({super.key});

  @override
  State<OwnerCodeScreen> createState() => _OwnerCodeScreenState();
}

class _OwnerCodeScreenState extends State<OwnerCodeScreen> {
  final TextEditingController _code = TextEditingController();
  bool _busy = false;
  String? _note;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _claim() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      await AuthScope.of(context).claimOwner(_code.text.trim());
      if (mounted) {
        setState(() => _note = 'تمام، الحساب ده بقى مالك الجهاز.');
      }
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() => _note = e.message);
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
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const ScreenHeader(title: 'كود المالك'),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.md,
                AppSpace.lg,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'الكود بيخلّي الجهاز ده مالك المنصة. بيتكتب مرة واحدة.',
                    style: AppText.body(t, size: 13),
                  ),
                  const SizedBox(height: AppSpace.md),
                  AppTextField(
                    key: const Key('owner-code'),
                    controller: _code,
                    label: 'الكود',
                    hint: 'GR-XXXX-XXXX',
                  ),
                  const SizedBox(height: AppSpace.md),
                  AppButton(
                    key: const Key('owner-claim'),
                    label: _busy ? 'بنتحقق…' : 'فعّل صلاحية المالك',
                    arrow: false,
                    height: 46,
                    onPressed: _busy ? null : _claim,
                  ),
                  if (_note != null) ...<Widget>[
                    const SizedBox(height: AppSpace.md),
                    Text(
                      _note!,
                      key: const Key('owner-note'),
                      style: AppText.body(t, size: 12.5).copyWith(
                        color: t.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
