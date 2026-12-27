import 'package:flutter/material.dart';

import '../../../models/gym_gallery.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/gym_icons.dart';
import '../../../theme/tokens.dart';
import '../../../widgets/tag.dart';

/// The row of photos under a gym's cover.
///
/// One row that scrolls sideways rather than a grid: a gallery is a sequence,
/// and a grid of six thumbnails makes the gym choose which of them to look at
/// instead of showing it the first one full size. Tapping any of them opens
/// that photo on the whole screen.
///
/// A member with no photos yet sees nothing at all: an empty gallery is not a
/// card that says "no photos", it is simply not there. The owner sees the door
/// to add them, because for him the empty state is the only thing on the page.
class GalleryStrip extends StatelessWidget {
  const GalleryStrip({
    super.key,
    required this.photos,
    this.coverId,
    this.isOwner = false,
    this.onOpen,
    this.onAdd,
  });

  final List<GymPhoto> photos;
  final String? coverId;
  final bool isOwner;

  /// Opens the photo at this index, full screen.
  final void Function(int index)? onOpen;

  /// The owner's door to add, reorder, remove and pick the cover.
  final VoidCallback? onAdd;

  static const double height = 132;
  static const double tileWidth = 184;

  bool _isCover(GymPhoto photo) {
    if (photos.isEmpty) {
      return false;
    }
    if (coverId == null) {
      return photos.first.id == photo.id;
    }
    return coverId == photo.id;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    if (photos.isEmpty) {
      if (!isOwner || onAdd == null) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: Material(
          color: t.elevated,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Container(
              height: height,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: t.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  GymIcon(GymIcons.addPhoto, color: t.action, size: 26),
                  const SizedBox(height: AppSpace.sm),
                  Text('أضف صور الجيم', style: AppText.body(t, size: 14)),
                  const SizedBox(height: 2),
                  Text(
                    'العضو بيشوفها على صفحتك',
                    style: AppText.caption(t, size: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final int tiles = photos.length + (isOwner && onAdd != null ? 1 : 0);
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        itemCount: tiles,
        separatorBuilder: (BuildContext _, int __) =>
            const SizedBox(width: AppSpace.sm),
        itemBuilder: (BuildContext context, int index) {
          if (index >= photos.length) {
            return _AddTile(onTap: onAdd!);
          }
          final GymPhoto photo = photos[index];
          return _PhotoTile(
            photo: photo,
            isCover: _isCover(photo),
            onTap: onOpen == null ? null : () => onOpen!(index),
          );
        },
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.photo,
    required this.isCover,
    this.onTap,
  });

  final GymPhoto photo;
  final bool isCover;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        width: GalleryStrip.tileWidth,
        height: GalleryStrip.height,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.memory(
              photo.bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              // A photo the phone cannot decode leaves its frame empty rather
              // than a broken-image mark over the gym's own page.
              errorBuilder: (BuildContext _, Object __, StackTrace? ___) =>
                  ColoredBox(color: t.elevated),
            ),
            if (isCover)
              PositionedDirectional(
                top: AppSpace.sm,
                start: AppSpace.sm,
                child: Tag(label: 'الغلاف', tone: TagTone.accent),
              ),
            Material(
              color: Colors.transparent,
              child: InkWell(onTap: onTap),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Material(
      color: t.elevated,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          width: 96,
          height: GalleryStrip.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: t.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              GymIcon(GymIcons.addPhoto, color: t.action, size: 24),
              const SizedBox(height: 6),
              Text('أضف صور', style: AppText.caption(t, size: 11)),
            ],
          ),
        ),
      ),
    );
  }
}
