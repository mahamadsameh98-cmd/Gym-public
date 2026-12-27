import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gym_gallery.dart';

/// The photos on each gym's page, kept on the device.
///
/// Same seam as the prices, offers and amenities stores: a record that would be
/// object storage plus a table in production, read through the client either
/// way. The photos are already downscaled before they reach this store, so a
/// gallery of a few is a few hundred kilobytes rather than a few megabytes.
class GymGalleryStore {
  static const String _key = 'gymreach.gym.gallery.v1';

  /// Writes are queued: two photos added quickly one after the other would
  /// otherwise both read the old list and the second would drop the first.
  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, dynamic>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } on FormatException {
      return <String, dynamic>{};
    }
    return <String, dynamic>{};
  }

  /// The gallery one gym has, or an empty one when it has never added a photo.
  Future<GymGallery> read(String gymId) async {
    final Map<String, dynamic> all = await _readAll();
    final Object? row = all[gymId];
    if (row is! Map<String, dynamic>) {
      return GymGallery.empty;
    }
    final List<GymPhoto> photos = <GymPhoto>[];
    final Object? list = row['photos'];
    if (list is List) {
      for (final Object? item in list) {
        if (item is! Map<String, dynamic>) {
          continue;
        }
        final Object? id = item['id'];
        final Object? b64 = item['b64'];
        if (id is! String || b64 is! String || b64.isEmpty) {
          continue;
        }
        try {
          photos.add(GymPhoto(id: id, bytes: base64Decode(b64)));
        } on FormatException {
          // One unreadable photo is dropped rather than failing the gallery.
          continue;
        }
      }
    }
    final Object? cover = row['cover'];
    return GymGallery(
      photos: photos,
      coverId: cover is String && cover.isNotEmpty ? cover : null,
    );
  }

  /// Replaces one gym's gallery with [gallery]: the same order, the same cover.
  Future<void> write(String gymId, GymGallery gallery) => _serial(() async {
        final Map<String, dynamic> all = await _readAll();
        all[gymId] = <String, dynamic>{
          'photos': <Map<String, String>>[
            for (final GymPhoto photo in gallery.photos)
              <String, String>{
                'id': photo.id,
                'b64': base64Encode(photo.bytes),
              },
          ],
          'cover': gallery.coverId,
        };
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(all));
      });
}
