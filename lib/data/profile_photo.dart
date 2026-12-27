import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'api_client.dart';

/// The member's profile photo, shared by the greeting and the account screen.
///
/// One instance lives in `app.dart` and is handed down with [PhotoScope], so a
/// photo picked on one screen shows up on the other without a reload. The bytes
/// themselves come from [ApiClient], which owns where they are kept.
class ProfilePhoto extends ChangeNotifier {
  ProfilePhoto(this._api);

  final ApiClient _api;

  Uint8List? _bytes;
  bool _loaded = false;

  /// The photo, or null while the member has none (initials are shown).
  Uint8List? get bytes => _bytes;

  /// False until the first read finishes, so the greeting does not flash
  /// initials for someone who has a photo.
  bool get loaded => _loaded;

  Future<void> load() async {
    final Uint8List? next = await _api.profilePhoto();
    _bytes = next;
    _loaded = true;
    notifyListeners();
  }

  /// Stores [bytes] and republishes it. Null clears the photo.
  Future<void> replace(Uint8List? bytes) async {
    await _api.setProfilePhoto(bytes);
    _bytes = bytes;
    _loaded = true;
    notifyListeners();
  }
}

/// Makes the photo reachable from anywhere below it, and rebuilds its
/// dependants when it changes.
class PhotoScope extends InheritedNotifier<ProfilePhoto> {
  const PhotoScope({
    super.key,
    required ProfilePhoto photo,
    required super.child,
  }) : super(notifier: photo);

  static ProfilePhoto? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PhotoScope>()?.notifier;
}
