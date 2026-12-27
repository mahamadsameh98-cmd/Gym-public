import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/auth_backdrop.dart';
import 'sign_in_screen.dart';
import 'sign_up_screen.dart';

/// The first screen a stranger sees: the mark, one line on what the app is, and
/// two doors. No field, no form, nothing to fill before the choice.
///
/// The poster sits on the hero gradient and the two actions sit on a solid base
/// underneath it, so the emerald outline keeps its contrast in both themes
/// instead of turning into emerald on navy.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen(
      {super.key,
      required this.auth,
      this.api,
      this.onBrowse});

  final AuthService auth;

  /// Opens the app without an account. An invitation, not a way past the door:
  /// a man who cannot see whether there is a gym near him closes the app, and
  /// the app has nothing to sell him until he has seen one.
  final VoidCallback? onBrowse;

  /// Needed only so a brand new member can choose his gym before he lands on
  /// the home screen. Null in previews, which do not sign up.
  final ApiClient? api;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext _) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: AuthBackdrop(
        child: Column(
          children: <Widget>[
            Expanded(
              child: Container(
                width: double.infinity,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.xxl),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        _mark(t),
                        const SizedBox(height: AppSpace.xl),
                        Text(
                          'Forma Radar',
                          textAlign: TextAlign.center,
                          style: AppText.h1(t, size: 32).copyWith(
                            color: Colors.white,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'جيمك وحصصك وخططك في مكان واحد.',
                          textAlign: TextAlign.center,
                          style: AppText.body(t, size: 14.5).copyWith(
                            color: Colors.white.withValues(alpha: 0.82),
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                // The sheet under the two doors keeps its own surface: the video
                // is behind the hero, not behind the buttons, so an emerald
                // outline keeps the contrast it has in both themes.
                color: t.card,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.card),
                ),
                border: Border(top: BorderSide(color: t.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.xl,
                    AppSpace.lg,
                    AppSpace.xl,
                    AppSpace.lg,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AppButton(
                        label: 'تسجيل الدخول',
                        onPressed: () =>
                            _open(context, SignInScreen(auth: auth)),
                      ),
                      const SizedBox(height: AppSpace.md),
                      AppButton(
                        label: 'حساب جديد',
                        tone: AppButtonTone.outline,
                        arrow: false,
                        onPressed: () => _open(
                            context,
                            SignUpScreen(
                                auth: auth,
                                api: api,
                                )),
                      ),
                      if (onBrowse != null) ...<Widget>[
                        const SizedBox(height: AppSpace.sm),
                        TextButton(
                          key: const Key('welcome-browse'),
                          onPressed: onBrowse,
                          child: Text(
                            'اتفرج الأول',
                            style: AppText.body(t, size: 15).copyWith(
                              color: Colors.white.withValues(alpha: 0.82),
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The app's own mark, the same artwork the launcher icon is cut from.
  Widget _mark(AppTokens t) {
    // The mark on its own: the artwork is on transparency and already carries
    // its own contrast, so a card behind it only dulls the green.
    return Image.asset(
      'assets/branding/forma-radar-mark.png',
      width: 96,
      height: 96,
      filterQuality: FilterQuality.high,
    );
  }
}
