import 'package:flutter/material.dart';

import '../../data/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/auth_backdrop.dart';
import '../../widgets/screen_header.dart';

/// Two steps on one screen: ask for the address, then take the code and the
/// new password.
///
/// The build has no server and no mail sender, so the code cannot arrive by
/// email. Rather than pretend, the screen shows the code it would have sent,
/// labelled as a review code. Nothing on this screen says an email went out.
class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  bool _busy = false;
  bool _codeStep = false;
  String? _error;
  String? _reviewCode;
  bool _accountExists = true;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final PasswordResetTicket ticket =
          await widget.auth.requestPasswordReset(_email.text);
      if (mounted) {
        setState(() {
          _codeStep = true;
          _reviewCode = ticket.reviewCode;
          _accountExists = ticket.accountExists;
          _code.text = ticket.reviewCode ?? '';
        });
      }
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _submitReset() async {
    if (_password.text != _confirm.text) {
      setState(() => _error = 'الباسوردين مش زي بعض');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.confirmPasswordReset(
        email: _email.text,
        code: _code.text,
        newPassword: _password.text,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(canonicalEmail(_email.text));
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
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
          child: Column(
            children: <Widget>[
              const ScreenHeader(
                title: 'استعادة الباسورد',
                foreground: Colors.white,
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.xl,
                    0,
                    AppSpace.xl,
                    AppSpace.xl,
                  ),
                  children: <Widget>[
                    Text(
                      _codeStep
                          ? 'اكتب الكود والباسورد الجديد.'
                          : 'اكتب الإيميل اللي سجلت بيه، ونجيبلك كود التحقق.',
                      style: AppText.caption(t, size: 13),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    AppTextField(
                      controller: _email,
                      label: 'الإيميل',
                      hint: 'name@example.com',
                      keyboardType: TextInputType.emailAddress,
                    ),
                    if (_codeStep) ...<Widget>[
                      const SizedBox(height: AppSpace.lg),
                      _reviewCodeBox(t),
                      const SizedBox(height: AppSpace.lg),
                      AppTextField(
                        controller: _code,
                        label: 'كود التحقق',
                        hint: '6 أرقام',
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: AppSpace.md),
                      AppTextField(
                        controller: _password,
                        label: 'الباسورد الجديد',
                        obscure: true,
                      ),
                      const SizedBox(height: AppSpace.md),
                      AppTextField(
                        controller: _confirm,
                        label: 'تأكيد الباسورد',
                        obscure: true,
                      ),
                      if (!_accountExists) ...<Widget>[
                        const SizedBox(height: AppSpace.sm),
                        Text(
                          'الإيميل ده مش متسجل على الجهاز، فالباسورد الجديد ده هيعمل حساب جديد.',
                          style: TextStyle(color: t.textMuted, fontSize: 12.5),
                        ),
                      ],
                    ],
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: AppSpace.sm),
                      Text(
                        _error!,
                        style: TextStyle(color: t.danger, fontSize: 12.5),
                      ),
                    ],
                    const SizedBox(height: AppSpace.lg),
                    AppButton(
                      label: _busy
                          ? 'لحظة…'
                          : (_codeStep ? 'غيّر الباسورد' : 'هات كود التحقق'),
                      busy: _busy,
                      onPressed:
                          _busy ? null : (_codeStep ? _submitReset : _request),
                    ),
                    if (_codeStep) ...<Widget>[
                      const SizedBox(height: AppSpace.sm),
                      AppButton(
                        label: 'ابعت كود جديد',
                        tone: AppButtonTone.ghost,
                        onPressed: _busy ? null : _request,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The code, shown because there is nowhere to send it.
  ///
  /// This block is the whole honesty of the screen: it says the build has no
  /// mail sender, and that the code appears here instead of in an inbox.
  Widget _reviewCodeBox(AppTokens t) {
    final String? code = _reviewCode;
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: t.tint,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: t.accent.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              GymIcon(GymIcons.info, size: 16, color: t.accent),
              const SizedBox(width: 8),
              Text(
                'كود المراجعة',
                style: AppText.label(t, size: 13),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (code != null) ...<Widget>[
            Text(
              code,
              style: AppText.h1(t, size: 26),
            ),
            const SizedBox(height: 8),
            Text(
              'النسخة دي لسه مفيش فيها سيرفر ولا بريد، فالكود بيظهر هنا بدل ما يوصلك على الإيميل. في النسخة اللي فيها سيرفر، الكود بيتبعت على بريدك ومش بيظهر على الشاشة.',
              style: AppText.caption(t, size: 13),
            ),
          ] else
            Text(
              'الكود اتبعت على بريدك.',
              style: AppText.caption(t, size: 13),
            ),
        ],
      ),
    );
  }
}
