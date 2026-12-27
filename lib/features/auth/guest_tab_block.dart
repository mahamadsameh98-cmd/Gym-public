import 'package:flutter/material.dart';

import '../../data/auth/auth_scope.dart';
import '../../data/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import 'sign_in_screen.dart';
import 'sign_up_screen.dart';

/// What a guest sees in place of a tab that only exists for a member.
///
/// A blank card or an empty progress screen is a dead end: it tells him the app
/// has nothing for him when the truth is that it has nothing for him *yet*. So
/// the tab says what lives behind it and gives him the two doors, instead of
/// leaving him to find the way back to the welcome screen.
class GuestTabBlock extends StatelessWidget {
  const GuestTabBlock({
    super.key,
    required this.title,
    required this.body,
  });

  /// What is behind the tab, in one line: «كارت العضوية».
  final String title;

  /// What registering gets him here, in one sentence.
  final String body;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final AuthService auth = AuthScope.of(context);
    void open(Widget screen) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (BuildContext _) => screen),
      );
    }

    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Icon(Icons.lock_outline, size: 40, color: t.textMuted),
                const SizedBox(height: AppSpace.lg),
                Text(
                  title,
                  key: const Key('guest-tab-title'),
                  textAlign: TextAlign.center,
                  style: AppText.h2(t),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: AppText.body(t).copyWith(color: t.textMuted),
                ),
                const SizedBox(height: AppSpace.xl),
                AppButton(
                  key: const Key('guest-tab-signup'),
                  label: 'اعمل حساب',
                  onPressed: () => open(SignUpScreen(auth: auth)),
                ),
                const SizedBox(height: AppSpace.sm),
                AppButton(
                  key: const Key('guest-tab-signin'),
                  label: 'عندي حساب',
                  tone: AppButtonTone.outline,
                  onPressed: () => open(SignInScreen(auth: auth)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
