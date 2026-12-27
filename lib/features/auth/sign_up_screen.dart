import 'package:flutter/material.dart';

import 'sign_in_screen.dart';
import '../onboarding/onboarding_flow.dart';

import '../../data/api_client.dart';
import '../../models/member.dart';
import '../../data/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/auth_backdrop.dart';
import '../../widgets/screen_header.dart';

/// Creating an account asks only what the product uses. No role picker: a new
/// account is an ordinary member, and provider status comes later from an
/// approved application.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen(
      {super.key,
      required this.auth,
      this.api,
      this.initialEmail = ''});

  /// The address a sign-in just told us has no account here. The form opens
  /// with it filled in, so the way forward is one tap and not a retype.
  final String initialEmail;

  final AuthService auth;

  /// Present in the app, null in previews. When it is here, a new member is
  /// taken to the gym list straight after his account exists.
  final ApiClient? api;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail);
  final TextEditingController _password = TextEditingController();
  // Empty on purpose: the governorate is his to fill, or to come from the
  // location he allows. A default of Cairo is a guess about where he lives.
  final TextEditingController _city = TextEditingController();
  final TextEditingController _area = TextEditingController();
  bool _busy = false;

  /// Whether he agreed to the app using his location. Off until he ticks it.
  bool _useLocation = false;
  String? _error;
  AuthFailureKind _errorKind = AuthFailureKind.other;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _city.dispose();
    _area.dispose();
    super.dispose();
  }

  /// A new account starts with no gym, and it is not sent to the picker.
  ///
  /// Signing up is not joining a gym: a member who has not subscribed to
  /// anything yet still belongs in the app, and home is where he finds one. The
  /// seeded gym is cleared so the account honestly starts with none, and home
  /// carries the card that opens the picker when he is ready.
  Future<void> _startWithoutGym() async {
    final ApiClient? api = widget.api;
    if (api == null) {
      return;
    }
    await api.setActiveAccount(
      _email.text,
      name: _name.text,
      city: _city.text,
      area: _area.text,
    );
    await api.setMemberArea(city: _city.text, area: _area.text);
    // The number he typed is part of his account, not only of the sign-up form:
    // the profile screen reads it back, and it used to be empty there.
    if (_phone.text.trim().isNotEmpty) {
      await api.updateProfile(phone: _phone.text.trim());
    }
    // The location answer is part of signing up: the area he typed is kept so
    // the nearby list has something to rank from, and nothing more is stored.
    // A member who declines keeps the app working with the ordinary order.
    await api.setLocationConsent(
      granted: _useLocation,
      city: _city.text,
      area: _area.text,
    );
    final Member me = await api.currentMember();
    await api.clearHomeGym(memberId: me.id);
  }

  Future<void> _submit() async {
    // Two taps in one frame would make the second call find the account the
    // first one just made, and answer "this address already has an account"
    // about the member's own new address.
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signUp(
        name: _name.text,
        phone: _phone.text,
        email: _email.text,
        password: _password.text,
        city: _city.text,
        area: _area.text,
      );
      // The account exists from here on. Nothing after this point may read as
      // "the account failed": a seeding step that threw used to show exactly
      // that, the member signed up again, and his own new address answered
      // that it was taken.
      if (mounted && widget.auth.lastSignUpLeftRecordPending) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
            'اتعمل الحساب ودخلت. ملفك لسه ما اتحفظش على السيرفر، وهيكمل أول ما تفتح التطبيق تاني.',
          ),
        ));
      }
      try {
        if (mounted) {
          await _startWithoutGym();
        }
      } on Object {
        // Starting with no gym is a convenience; his account is already made
        // and home can clear the gym again.
      }
      // Who he is, where he is, and what he cares about: one screen each, after
      // the account exists and before the app opens. The last step pops back to
      // the app's first route, so nothing here returns to a sign-up form.
      if (mounted && widget.api != null) {
        await runOnboarding(context, api: widget.api!, auth: widget.auth);
        return;
      }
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
      // Anything that is not an auth failure is still a failure he has to see:
      // silence here is how a created account looks like a dead button.
      if (mounted) {
        setState(() {
          _error = 'حصلت مشكلة وإحنا بنعمل الحساب. جرّب تاني.';
          _errorKind = AuthFailureKind.other;
        });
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
      backgroundColor: Colors.transparent,
      body: AuthBackdrop(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.xxl),
            children: <Widget>[
              const ScreenHeader(
                title: 'حساب جديد',
                subtitle: 'دقيقة وتكون جوه',
                foreground: Colors.white,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppTextField(
                        key: const Key('signup-name'),
                        controller: _name,
                        label: 'الاسم'),
                    const SizedBox(height: AppSpace.md),
                    AppTextField(
                      key: const Key('signup-phone'),
                      controller: _phone,
                      label: 'الموبايل',
                      hint: '01xxxxxxxxx',
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: AppSpace.md),
                    AppTextField(
                      key: const Key('signup-email'),
                      controller: _email,
                      label: 'الإيميل',
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: AppSpace.md),
                    AppTextField(
                      key: const Key('signup-password'),
                      controller: _password,
                      label: 'الباسورد',
                      hint: '8 حروف على الأقل',
                      obscure: true,
                    ),
                    const SizedBox(height: AppSpace.md),
                    // Consent is asked once, here, and it is a real choice: with
                    // it off the nearby list keeps its ordinary order.
                    Row(
                      children: <Widget>[
                        Checkbox(
                          key: const Key('signup-use-location'),
                          value: _useLocation,
                          onChanged: (bool? v) =>
                              setState(() => _useLocation = v ?? false),
                        ),
                        Expanded(
                          child: Text(
                            'استخدم منطقتي اللي كتبتها فوق ترتب لي الجيمات القريبة مني.',
                            style: AppText.meta(t, size: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.md),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: AppSpace.sm),
                      Text(
                        _error!,
                        style: TextStyle(color: t.danger, fontSize: 12.5),
                      ),
                      // An address that already has an account is not a dead
                      // end: the way out is the sign-in form, with the email he
                      // just typed already in it.
                      if (_errorKind == AuthFailureKind.emailInUse)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: AppButton(
                            key: const Key('signup-go-sign-in'),
                            label: 'سجّل دخول بدل كده',
                            tone: AppButtonTone.outline,
                            arrow: false,
                            expand: false,
                            onPressed: () => Navigator.of(context).pushReplacement(
                              MaterialPageRoute<void>(
                                builder: (BuildContext _) => SignInScreen(
                                  auth: widget.auth,
                                  initialEmail: _email.text.trim(),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: AppSpace.lg),
                    AppButton(
                      key: const Key('signup-submit'),
                      label: _busy ? 'بنعمل الحساب…' : 'اعمل الحساب',
                      onPressed: _busy ? null : _submit,
                    ),
                    const SizedBox(height: AppSpace.md),
                    Text(
                      'لو بتدرب أو بتشتغل في التغذية، هتقدم من جوه التطبيق بعد ما تعمل الحساب.',
                      style: AppText.meta(t, size: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
