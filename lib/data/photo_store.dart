import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

/// Where the member's profile photo lives while there is no backend.
///
/// The screens never touch this: they ask [ApiClient] for the photo and hand a
/// new one back, so moving the bytes to a server later is a change in one
/// class, not in any widget.
abstract class PhotoStore {
  /// The stored photo, or null when the member has not set one.
  Future<Uint8List?> read();

  /// Replaces the stored photo.
  Future<void> write(Uint8List bytes);

  /// Removes it, falling back to initials.
  Future<void> clear();
}

/// Keeps the photo on the device: base64 in shared preferences, which works on
/// Android and on the web build without a second code path. The image is
/// already downscaled to 512px before it gets here.
class PrefsPhotoStore implements PhotoStore {
  PrefsPhotoStore({String? key}) : _key = key ?? defaultKey;

  /// The member's own photo.
  static const String defaultKey = 'gymreach.profile.photo.v1';

  /// A provider's photo, one key per provider, on the same device store.
  static String keyFor(String providerId) =>
      'gymreach.provider.photo.v1.$providerId';

  final String _key;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<Uint8List?> read() async {
    final SharedPreferences prefs = await _prefs;
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return base64Decode(raw);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(Uint8List bytes) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, base64Encode(bytes));
  }

  @override
  Future<void> clear() async {
    final SharedPreferences prefs = await _prefs;
    await prefs.remove(_key);
  }
}
