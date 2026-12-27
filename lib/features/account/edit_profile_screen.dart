import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/auth/auth_service.dart';
import '../../data/profile_photo.dart';
import '../../models/member.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/profile_image.dart';
import '../../widgets/app_button.dart';
import '../../widgets/avatar.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';

/// His own details, editable.
///
/// Name and phone are his to change here. The photo is on حسابي, where the
/// avatar already carries the edit badge. The address is not on this screen:
/// changing it changes which account this is, so it gets its own decision and
/// its own consequence line rather than riding along with a name change.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.api, required this.auth});

  final ApiClient api;

  /// The address lives on the session, and moving it is an auth action.
  final AuthService auth;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _email = TextEditingController();

  bool _loading = true;
  bool _emailUnderstood = false;

  /// True once the typed address is not the one he signed in with.
  bool get _emailChanged =>
      _email.text.trim().toLowerCase() != _signedInAddress;

  String _signedInAddress = '';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Member me = await widget.api.currentMember();
    final Session? session = await widget.auth.current();
    if (!mounted) {
      return;
    }
    setState(() {
      _name.text = me.name;
      _phone.text = me.phone;
      _email.text = session?.email ?? '';
      _signedInAddress = (session?.email ?? '').toLowerCase();
      _loading = false;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final Member updated = await widget.api.updateProfile(
        name: _name.text,
        phone: _phone.text,
      );
      if (_emailChanged && mounted) {
        // The address moves last, after the name and photo are saved: the new
        // account starts empty, so anything saved after it would be saved into
        // the wrong record.
        await widget.auth.changeEmail(_email.text, name: _name.text);
      }
      if (mounted) {
        Navigator.of(context).pop(updated);
      }
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } on ProfileFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _pickPhoto() async {
    final picked = await pickProfilePhoto(context);
    if (picked != null && mounted) {
      await PhotoScope.maybeOf(context)?.replace(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const ScreenHeader(
              title: 'تعديل بياناتي',
              subtitle: 'اسمك ورقمك وصورتك',
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.xl,
                        AppSpace.sm,
                        AppSpace.xl,
                        AppSpace.xxl,
                      ),
                      children: <Widget>[
                        Center(
                          child: MemberAvatar(
                            name: _name.text,
                            photo: PhotoScope.maybeOf(context)?.bytes,
                            size: 84,
                            onTap: _pickPhoto,
                            showEditBadge: true,
                          ),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Center(
                          child: AppButton(
                            // Outline, not ghost: the ghost tone sits too dark
                            // against the navy surface to read as an action.
                            label: 'غيّر الصورة',
                            tone: AppButtonTone.outline,
                            arrow: false,
                            expand: false,
                            height: 40,
                            onPressed: _pickPhoto,
                          ),
                        ),
                        const SizedBox(height: AppSpace.xl),
                        AppTextField(
                          controller: _name,
                          label: 'الاسم',
                          hint: 'اسمك زي ما تحب يظهر',
                        ),
                        const SizedBox(height: AppSpace.md),
                        // A phone number is read left to right even on an
                        // Arabic screen, so the plus stays in front of the
                        // digits. Right aligned so it lines up with the other
                        // fields; the label above it stays Arabic.
                        AppTextField(
                          controller: _phone,
                          label: 'الموبايل',
                          hint: '+20 10 1234 5678',
                          keyboardType: TextInputType.phone,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.right,
                        ),
                        const SizedBox(height: 6),
                        // Said plainly: there is no SMS in this build, so the
                        // number is saved as typed and nothing claims it was
                        // verified.
                        Text(
                          'الرقم بيتحفظ زي ما كتبته. مفيش رسالة تحقق في النسخة دي، فمش بنقول إنه متأكد.',
                          style: AppText.caption(t, size: 13),
                        ),
                        const SizedBox(height: AppSpace.lg),
                        AppTextField(
                          controller: _email,
                          label: 'الإيميل',
                          hint: 'name@example.com',
                          keyboardType: TextInputType.emailAddress,
                        ),
                        if (_emailChanged) ...<Widget>[
                          const SizedBox(height: AppSpace.md),
                          _emailWarning(t),
                        ],
                        if (_error != null) ...<Widget>[
                          const SizedBox(height: AppSpace.md),
                          Text(
                            _error!,
                            style: TextStyle(color: t.danger, fontSize: 12.5),
                          ),
                        ],
                        const SizedBox(height: AppSpace.xl),
                        AppButton(
                          label: _busy ? 'بنحفظ…' : 'احفظ',
                          busy: _busy,
                          onPressed:
                              _busy || (_emailChanged && !_emailUnderstood)
                                  ? null
                                  : _save,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// The warning that has to be read before the address can move.
  ///
  /// A second tap is not enough for something that cannot be undone, so the
  /// save button stays disabled until he ticks the box. It says what is lost
  /// and what is kept, in that order.
  Widget _emailWarning(AppTokens t) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: t.danger.withValues(alpha: 0.08),
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: t.danger.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'لو غيّرت الإيميل، الحساب بيبدأ من الأول',
            style: AppText.label(t, size: 14).copyWith(color: t.danger),
          ),
          const SizedBox(height: 8),
          Text(
            'العضوية والزيارات والنقاط والكارت مش هيفضلوا معاك. '
            'الاسم والصورة بس اللي هيفضلوا. الحساب القديم مش بيرجع، ومفيش رجوع بعد الحفظ.',
            style: AppText.caption(t, size: 13).copyWith(height: 1.5),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Checkbox(
                value: _emailUnderstood,
                activeColor: t.danger,
                onChanged: (bool? v) =>
                    setState(() => _emailUnderstood = v ?? false),
              ),
              Expanded(
                child: Text(
                  'فاهم إني هخسر كل التقدم اللي على الإيميل القديم',
                  style: AppText.caption(t, size: 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
