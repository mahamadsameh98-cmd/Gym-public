import 'dart:typed_data';

/// One photo in a gym's gallery.
class GymPhoto {
  const GymPhoto({required this.id, required this.bytes});

  /// The cover is held by id, not by position, so dragging a photo to the
  /// front never silently changes the picture the page opens on.
  final String id;

  final Uint8List bytes;
}

/// The photos a gym shows, in the order the gym put them in, and which one of
/// them is the cover.
///
/// The cover is a photo from this list rather than a separate upload: a gym
/// that has to upload the same picture twice ends up with a cover that no
/// longer matches anything in its gallery.
class GymGallery {
  const GymGallery({
    this.photos = const <GymPhoto>[],
    this.coverId,
  });

  final List<GymPhoto> photos;

  /// The photo the page opens on. Null when the gym never picked one, and the
  /// first photo stands in: a gallery with photos and no cover is a gym that
  /// has not decided yet, not a page with a hole where the cover goes.
  final String? coverId;

  static const GymGallery empty = GymGallery();

  bool get isEmpty => photos.isEmpty;

  int get length => photos.length;

  GymPhoto? get cover {
    if (photos.isEmpty) {
      return null;
    }
    for (final GymPhoto photo in photos) {
      if (photo.id == coverId) {
        return photo;
      }
    }
    return photos.first;
  }

  bool isCover(String photoId) => cover?.id == photoId;

  /// The same gallery with [photo] added at the end.
  ///
  /// The first photo a gym adds becomes its cover, because a gym with one photo
  /// and no cover would show the app's own band instead of the picture it just
  /// uploaded.
  GymGallery withPhoto(GymPhoto photo) {
    final List<GymPhoto> next = <GymPhoto>[...photos, photo];
    return GymGallery(photos: next, coverId: coverId ?? photo.id);
  }

  /// The same gallery without [photoId]. Removing the cover hands the cover to
  /// the photo that takes its place, so the page never loses its picture.
  GymGallery without(String photoId) {
    final List<GymPhoto> next = <GymPhoto>[
      for (final GymPhoto photo in photos)
        if (photo.id != photoId) photo,
    ];
    final bool wasCover = coverId == photoId;
    return GymGallery(
      photos: next,
      coverId: wasCover ? (next.isEmpty ? null : next.first.id) : coverId,
    );
  }

  /// The same gallery with one photo moved, using the indexes the reorderable
  /// list hands back.
  GymGallery reordered(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= photos.length) {
      return this;
    }
    int target = newIndex;
    if (target > oldIndex) {
      target -= 1;
    }
    if (target < 0 || target >= photos.length || target == oldIndex) {
      return this;
    }
    final List<GymPhoto> next = List<GymPhoto>.of(photos);
    final GymPhoto moved = next.removeAt(oldIndex);
    next.insert(target, moved);
    return GymGallery(photos: next, coverId: coverId);
  }

  GymGallery withCover(String photoId) {
    if (!photos.any((GymPhoto p) => p.id == photoId)) {
      return this;
    }
    return GymGallery(photos: photos, coverId: photoId);
  }
}
