import 'package:flutter/material.dart';

import '../../data/auth/auth_scope.dart';
import '../../data/auth/auth_service.dart';
import '../../data/auth/guest_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import 'sign_in_screen.dart';
import 'sign_up_screen.dart';

/// One door for a guest who reached something that needs an identity.
///
/// It sits on the action and nowhere else: the lists a guest can read never
/// call it, so he is never stopped from looking at a gym before he has decided
/// there is one worth joining. When he does reach for a booking, a subscribe or
/// a coach's number, this says what registering gets him and gives him the two
/// doors, in the words he already knows from the welcome screen.
Future<void> askToRegister(
  BuildContext context, {
  required String action,
}) async {
  if (!GuestScope.of(context)) {
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: TokensScope.of(context).surface,
    builder: (BuildContext sheetContext) => _RegisterSheet(action: action),
  );
}

class _RegisterSheet extends StatelessWidget {
  const _RegisterSheet({required this.action});

  /// What he was trying to do, in his words: «تحجز», «تشترك», «تكلّم المدرب».
  final String action;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final AuthService auth = AuthScope.of(context);
    void open(Widget screen) {
      Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (BuildContext _) => screen),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'سجل عشان $action',
              key: const Key('guest-gate-title'),
              textAlign: TextAlign.center,
              style: AppText.h2(t),
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              'التسجيل بيديك اشتراكك في مكان واحد، وكارت العضوية بالكود اللي '
              'بتدخل بيه الجيم، ومتابعة تمارينك وأكلك.',
              key: const Key('guest-gate-body'),
              textAlign: TextAlign.center,
              style: AppText.body(t).copyWith(color: t.textMuted),
            ),
            const SizedBox(height: AppSpace.lg),
            AppButton(
              key: const Key('guest-gate-signup'),
              label: 'اعمل حساب',
              onPressed: () => open(SignUpScreen(auth: auth)),
            ),
            const SizedBox(height: AppSpace.sm),
            AppButton(
              key: const Key('guest-gate-signin'),
              label: 'عندي حساب',
              tone: AppButtonTone.outline,
              onPressed: () => open(SignInScreen(auth: auth)),
            ),
          ],
        ),
      ),
    );
  }
}
