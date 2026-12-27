import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/auth/auth_service.dart';
import '../../data/auth/mock_auth_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/auth_backdrop.dart';
import 'password_reset_screen.dart';
import 'sign_up_screen.dart';

/// The first screen when nobody is signed in. Sign in, or go to sign up. No
/// role picker: everyone is a member until the app says otherwise.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.auth, this.initialEmail = ''});

  final AuthService auth;

  /// Filled in when the member arrives from a sign-up that said the address
  /// already has an account, so he does not type it twice.
  final String initialEmail;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail);
  final TextEditingController _password = TextEditingController();
  bool _busy = false;
  String? _error;

  /// Why the last attempt failed, so the screen can offer the next step for
  /// the one failure that has one.
  AuthFailureKind _errorKind = AuthFailureKind.other;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signIn(
        email: _email.text,
        password: _password.text,
      );
      // Signed in: this form is a pushed route over the app. The root swaps to
      // the shell underneath it, so the form has to come off the stack or it
      // sits on top of the app the member just entered.
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _errorKind = e.kind;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _error = 'حصلت مشكلة وإحنا بندخّلك. جرّب تاني.';
          _errorKind = AuthFailureKind.other;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// The address has no account on this device: the way forward is to make one
  /// with it, so the sign-up form opens with the address already in it.
  Future<void> _createAccount() async {
    final String address = _email.text.trim();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) =>
            SignUpScreen(auth: widget.auth, initialEmail: address),
      ),
    );
  }

  /// The reset screen hands back the address it reset, so the form is filled
  /// in when the member returns and they only type the new password.
  Future<void> _forgot() async {
    final Object? result = await Navigator.of(context).push<Object?>(
      MaterialPageRoute<Object?>(
        builder: (BuildContext _) => PasswordResetScreen(auth: widget.auth),
      ),
    );
    if (result is String && mounted) {
      setState(() {
        _email.text = result;
        _password.clear();
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AuthBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.xl,
              AppSpace.xxl,
              AppSpace.xl,
              AppSpace.xl,
            ),
            children: <Widget>[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.tint,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: t.border),
                  ),
                  child: GymIcon(GymIcons.dumbbell, size: 26, color: t.action),
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              Text(
                'تسجيل الدخول',
                style: AppText.h1(t, size: 24).copyWith(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'ادخل بإيميلك وباسوردك.',
                style: AppText.caption(t, size: 13).copyWith(
                  color: Colors.white.withValues(alpha: 0.82),
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              AppTextField(
                controller: _email,
                label: 'الإيميل',
                hint: 'name@example.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: AppSpace.md),
              AppTextField(
                controller: _password,
                label: 'الباسورد',
                obscure: true,
              ),
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: InkWell(
                  onTap: _busy ? null : _forgot,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 6,
                    ),
                    child: Text(
                      'نسيت الباسورد؟',
                      style: TextStyle(
                        color: t.action,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpace.sm),
                Text(
                  _error!,
                  key: const Key('signin-error'),
                  style: TextStyle(color: t.danger, fontSize: 12.5),
                ),
                // A failure with a way forward carries it. Saying only what is
                // wrong leaves a member at a dead end on the screen that is
                // supposed to let him in.
                if (_errorKind == AuthFailureKind.noAccountOnDevice) ...<Widget>[
                  const SizedBox(height: 4),
                  GestureDetector(
                    key: const Key('signin-create-account'),
                    onTap: _busy ? null : _createAccount,
                    child: Text(
                      'اعمل حساب بالإيميل ده',
                      style: TextStyle(
                        color: t.action,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: AppSpace.lg),
              AppButton(
                label: _busy ? 'لحظة…' : 'دخول',
                onPressed: _busy ? null : _submit,
              ),
              const SizedBox(height: AppSpace.md),
              Center(
                child: GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext _) =>
                          SignUpScreen(auth: widget.auth),
                    ),
                  ),
                  child: Text(
                    'معندكش حساب؟ اعمل واحد',
                    style: TextStyle(
                      color: t.action,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              // The demo credentials are a development convenience, not part of
              // the screen a visitor meets: debug builds only.
              if (kDebugMode) ...<Widget>[
                const SizedBox(height: AppSpace.xl),
                Container(
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: AppRadius.smAll,
                  ),
                  child: Text(
                    'نسخة تجريبية: ${MockAuthService.demoEmail} / '
                    '${MockAuthService.demoPassword}',
                    style: AppText.meta(t, size: 13),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
