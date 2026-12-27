import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';

/// The member's photo, or their initials when there is none.
///
/// A gold hairline rings it, the same mark the sheet uses on the greeting.
/// [onTap] turns it into the edit affordance: the camera badge shows on the
/// account screen, not in the greeting.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.name,
    this.photo,
    this.size = 46,
    this.onTap,
    this.showEditBadge = false,
  });

  final String name;

  /// Encoded image bytes, or null for the initials fallback.
  final Uint8List? photo;

  final double size;
  final VoidCallback? onTap;
  final bool showEditBadge;

  static String initials(String name) {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return '?';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final Widget inner = photo != null
        ? ClipOval(
            child: Image.memory(
              photo!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          )
        : Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xFF0F6B50), Color(0xFF101C2C)],
              ),
              shape: BoxShape.circle,
            ),
            child: Text(
              initials(name),
              style: AppText.button(t, size: size * 0.36).copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          );

    final Widget ringed = Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: t.accent, width: 1.4),
      ),
      child: inner,
    );

    if (onTap == null) {
      return ringed;
    }
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          ringed,
          if (showEditBadge)
            Positioned(
              bottom: -2,
              left: -2,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: t.action,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.background, width: 1.6),
                ),
                child: Center(
                  child: GymIcon(
                    GymIcons.addPhoto,
                    size: 12,
                    color: t.onAction,
                    strokeWidth: 2.1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
