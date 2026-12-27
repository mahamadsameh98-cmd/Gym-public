import 'package:flutter/material.dart';

import '../../data/profile_photo.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/profile_image.dart';
import '../../widgets/app_button.dart';
import '../../widgets/avatar.dart';
import '../../widgets/screen_header.dart';

/// «صورة البروفايل»: the photo, one button to change it, one to take it away.
///
/// The picker is the phone's own, so this screen is the smallest thing that can
/// hold the decision: see it, change it, clear it.
class ProfilePhotoScreen extends StatefulWidget {
  const ProfilePhotoScreen({super.key, this.name = ''});

  final String name;

  @override
  State<ProfilePhotoScreen> createState() => _ProfilePhotoScreenState();
}

class _ProfilePhotoScreenState extends State<ProfilePhotoScreen> {
  bool _busy = false;

  Future<void> _pick() async {
    final picked = await pickProfilePhoto(context);
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    await PhotoScope.maybeOf(context)?.replace(picked);
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    setState(() => _busy = true);
    await PhotoScope.maybeOf(context)?.replace(null);
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final ProfilePhoto? photo = PhotoScope.maybeOf(context);
    final bool has = photo?.bytes != null;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const ScreenHeader(title: 'صورة البروفايل'),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.lg,
                AppSpace.lg,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Center(
                    child: MemberAvatar(
                      name: widget.name,
                      photo: photo?.bytes,
                      size: 112,
                    ),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  AppButton(
                    key: const Key('photo-change'),
                    label: _busy ? 'بنجهّز…' : 'غيّر الصورة',
                    tone: AppButtonTone.outline,
                    arrow: false,
                    height: 46,
                    onPressed: _busy ? null : _pick,
                  ),
                  if (has) ...<Widget>[
                    const SizedBox(height: AppSpace.sm),
                    AppButton(
                      key: const Key('photo-clear'),
                      label: 'شيل الصورة',
                      tone: AppButtonTone.destructive,
                      arrow: false,
                      height: 46,
                      onPressed: _busy ? null : _clear,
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
