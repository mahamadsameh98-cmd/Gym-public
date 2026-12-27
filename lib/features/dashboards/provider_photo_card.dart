import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/profile_image.dart';
import '../../widgets/app_button.dart';

/// The provider's own photo.
///
/// Its own switch: while the owner keeps «صورة البروفايل» closed the card shows
/// the initials and says the photo is not open, rather than offering a control
/// that would be refused.
class ProviderPhotoCard extends StatefulWidget {
  const ProviderPhotoCard({
    required this.api,
    required this.gymId,
    required this.gymName,
    required this.enabled,
  });

  final ApiClient api;
  final String gymId;
  final String gymName;
  final bool enabled;

  @override
  State<ProviderPhotoCard> createState() => ProviderPhotoCardState();
}

class ProviderPhotoCardState extends State<ProviderPhotoCard> {
  Uint8List? _bytes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Uint8List? bytes = await widget.api.providerPhoto(widget.gymId);
    if (mounted) setState(() => _bytes = bytes);
  }

  Future<void> _pick() async {
    final Uint8List? picked = await pickProfilePhoto(context);
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.api.setProviderPhoto(widget.gymId, picked);
      if (mounted) setState(() => _bytes = picked);
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e is ProfileFailure ? e.message : '$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Row(
      children: <Widget>[
        CircleAvatar(
          radius: 24,
          backgroundColor: t.tint,
          backgroundImage: _bytes == null ? null : MemoryImage(_bytes!),
          child: _bytes == null
              ? Text(
                  widget.gymName.characters.first,
                  style: AppText.h2(t, size: 18).copyWith(color: t.text),
                )
              : null,
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Text(
            widget.enabled
                ? 'صورتك بتظهر للاعبين. تقدر تغيّرها في أي وقت.'
                : 'الإدارة لسه ما اتفتحتش صورة البروفايل. الصورة بتتفتح من صلاحيات المقدم.',
            style: AppText.caption(t, size: 13),
          ),
        ),
        if (widget.enabled)
          AppButton(
            key: const Key('provider-photo-change'),
            label: _busy ? 'بيتحفظ…' : 'غيّر الصورة',
            tone: AppButtonTone.outline,
            arrow: false,
            expand: false,
            height: 36,
            onPressed: _busy ? null : _pick,
          ),
      ],
    );
  }
}
