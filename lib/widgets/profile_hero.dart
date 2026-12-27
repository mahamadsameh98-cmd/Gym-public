import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/surfaces.dart';
import 'inline_edit.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';
import 'tag.dart';

/// The top of a provider's page: the cover, the round photo overlapping it, and
/// under the cover the name with its mark, then the provider's short line.
///
/// The cover is a clean picture. No name, no badge, no scrim over it: text on a
/// photograph he chose is text he cannot remove, and he asked for a cover he can
/// change, not a banner with the name baked into it.
///
/// The camera marks are drawn only when [onEditCover] or [onEditPhoto] is given,
/// which the pages do only for the provider looking at his own page.
class ProfileHero extends StatelessWidget {
  const ProfileHero({
    super.key,
    required this.name,
    required this.headline,
    required this.line,
    required this.photo,
    required this.cover,
    this.badge,
    this.rating,
    this.onEditCover,
    this.onEditPhoto,
    this.onEditText,
    this.onSaveName,
    this.onSaveHeadline,
  });

  /// The name, under the cover.
  final String name;

  /// The provider's short line, under his name.
  final String headline;

  /// The caption under the name block: where he works, how far, and so on.
  final String line;

  /// The provider's own photo, or null for his initial.
  final Future<Uint8List?> photo;

  /// The provider's own cover, or null for the app's band.
  final Future<Uint8List?> cover;

  /// The mark beside the name: verified for a coach, his badge for a gym.
  final Widget? badge;

  /// The provider's rating, right under the name where the photo's line runs.
  /// Absent when there is nothing to show: a page with no ratings yet draws no
  /// stars at all, because five empty ones read as a zero.
  final Widget? rating;

  /// Owner only: change the cover.
  final VoidCallback? onEditCover;

  /// Owner only: change the round photo.
  final VoidCallback? onEditPhoto;

  /// Owner only: change the words on the page, where he reads them. Kept for
  /// the pages that still open the whole text at once.
  final VoidCallback? onEditText;

  /// Owner only: the name and the line under it, each with its own pencil and
  /// each edited where it is written. Null for a member, and for a provider
  /// with no grant on that element.
  final Future<void> Function(String value)? onSaveName;
  final Future<void> Function(String value)? onSaveHeadline;

  static const double coverHeight = 176;
  static const double avatar = 96;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: coverHeight + avatar / 2,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SizedBox(
                  height: coverHeight,
                  child: _CoverBand(cover: cover, tokens: t),
                ),
              ),
              Positioned(
                top: 6,
                left: 6,
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: GymIcon(
                    GymIcons.chevron,
                    size: 18,
                    color: t.text,
                    flip: true,
                  ),
                  color: t.text,
                  style: IconButton.styleFrom(
                    backgroundColor: t.surface,
                    side: BorderSide(color: t.border),
                  ),
                ),
              ),
              // The owner's camera on the cover: a small mark on the picture,
              // not a control a member ever sees.
              if (onEditCover != null)
                Positioned(
                  top: 10,
                  right: 10,
                  child: _CameraMark(
                    key: const Key('profile-edit-cover'),
                    label: 'غيّر الغلاف',
                    onTap: onEditCover!,
                    tokens: t,
                  ),
                ),
              // The photo, half over the cover.
              Positioned(
                top: coverHeight - avatar / 2,
                right: AppSpace.lg,
                child: SizedBox(
                  width: avatar,
                  height: avatar,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      FutureBuilder<Uint8List?>(
                        future: photo,
                        builder:
                            (BuildContext context, AsyncSnapshot<Uint8List?> s) {
                          final Uint8List? bytes = s.data;
                          return Container(
                            width: avatar,
                            height: avatar,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: t.tint,
                              border: Border.all(color: t.background, width: 3),
                              image: bytes == null
                                  ? null
                                  : DecorationImage(
                                      image: MemoryImage(bytes),
                                      fit: BoxFit.cover,
                                    ),
                            ),
                            child: bytes == null
                                ? Text(
                                    name.characters.first,
                                    style: TextStyle(
                                      color: t.text,
                                      fontSize: 34,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                : null,
                          );
                        },
                      ),
                      if (onEditPhoto != null)
                        Positioned(
                          left: -2,
                          bottom: -2,
                          child: _CameraMark(
                            key: const Key('profile-edit-photo'),
                            label: 'غيّر الصورة',
                            small: true,
                            onTap: onEditPhoto!,
                            tokens: t,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Under the cover: the name with its mark, then his short line.
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.sm,
            AppSpace.lg,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Flexible(
                    child: onSaveName == null
                        ? Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.h1(t, size: 21),
                          )
                        // The name edits where it is written: the pencil sits
                        // beside it, and tapping turns this one line into a
                        // field without leaving the page.
                        : InlineEdit(
                            value: name,
                            label: 'الاسم',
                            enabled: true,
                            textStyle: AppText.h1(t, size: 21),
                            pencilKey: const Key('profile-edit-name'),
                            fieldKey: const Key('profile-field-name'),
                            onSave: onSaveName!,
                          ),
                  ),
                  if (badge != null) ...<Widget>[
                    const SizedBox(width: 8),
                    badge!,
                  ],
                  if (onEditText != null) ...<Widget>[
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: 'عدّل بياناتك',
                      child: GestureDetector(
                        key: const Key('profile-edit-text'),
                        onTap: onEditText,
                        child: GymIcon(
                          GymIcons.settings,
                          size: 16,
                          color: t.textMuted,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (rating != null) ...<Widget>[
                const SizedBox(height: 6),
                rating!,
              ],
              const SizedBox(height: 4),
              if (onSaveHeadline == null)
                Text(headline, style: AppText.body(t, size: 13))
              else
                InlineEdit(
                  value: headline,
                  label: 'السطر اللي تحت الاسم',
                  enabled: true,
                  emptyHint: 'اكتب سطر تحت اسمك',
                  textStyle: AppText.body(t, size: 13),
                  pencilKey: const Key('profile-edit-headline'),
                  fieldKey: const Key('profile-field-headline'),
                  onSave: onSaveHeadline!,
                ),
              const SizedBox(height: 3),
              Text(line, style: AppText.caption(t, size: 13)),
            ],
          ),
        ),
      ],
    );
  }
}

/// The cover picture, or the band that stands in for it when he has none.
///
/// No scrim and no text: this is his picture, and it is meant to be readable as
/// a picture.
class _CoverBand extends StatelessWidget {
  const _CoverBand({required this.cover, required this.tokens});

  final Future<Uint8List?> cover;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return FutureBuilder<Uint8List?>(
      future: cover,
      builder: (BuildContext context, AsyncSnapshot<Uint8List?> s) {
        final Uint8List? bytes = s.data;
        return DecoratedBox(
          decoration: BoxDecoration(
            // The ground with the emerald light in it, painted whether or not
            // there is a picture: the picture is drawn over it once it has
            // decoded, and until then the band shows this instead of a hole.
            // An empty band of hero gradient read as a green banner, so the
            // stand-in is the ground itself.
            color: bytes != null || t.isDark ? null : t.tint,
            gradient: t.isDark ? AppSurfaces.headLight(t) : null,
            border: Border(bottom: BorderSide(color: t.borderStrong)),
            image: bytes == null
                ? null
                : DecorationImage(
                    image: MemoryImage(bytes),
                    fit: BoxFit.cover,
                  ),
          ),
          child: bytes == null
              ? Center(
                  child: Text(
                    'لسه مفيش غلاف',
                    key: const Key('profile-cover-empty'),
                    style: AppText.caption(t, size: 13),
                  ),
                )
              : null,
        );
      },
    );
  }
}

/// The owner's way in: a small camera mark, on the thing it changes.
class _CameraMark extends StatelessWidget {
  const _CameraMark({
    super.key,
    required this.label,
    required this.onTap,
    required this.tokens,
    this.small = false,
  });

  final String label;
  final VoidCallback onTap;
  final AppTokens tokens;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    final double size = small ? 30 : 34;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: t.surface,
            shape: BoxShape.circle,
            border: Border.all(color: t.border),
          ),
          child: Center(
            child: GymIcon(
              GymIcons.addPhoto,
              size: small ? 15 : 17,
              color: t.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// The mark a verified coach wears, kept here so both kinds read the same.
Widget verifiedTag() => const Tag(label: 'متحقق', tone: TagTone.action);
