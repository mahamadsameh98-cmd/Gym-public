import 'package:shared_preferences/shared_preferences.dart';

/// Where the member's light or dark choice lives while there is no backend.
///
/// The app asks this before the first frame, so a member who chose light mode
/// never sees a flash of navy on launch. Dark is the app's own default; the
/// store only remembers a choice that was made.
abstract class ThemeStore {
  /// True when the member last chose the dark set.
  Future<bool> readDark();

  /// Remembers the choice.
  Future<void> writeDark(bool dark);
}

/// Keeps the choice in shared preferences, next to the profile photo.
class PrefsThemeStore implements ThemeStore {
  static const String _key = 'gymreach.theme.dark.v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<bool> readDark() async {
    final SharedPreferences prefs = await _prefs;
    return prefs.getBool(_key) ?? true;
  }

  @override
  Future<void> writeDark(bool dark) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setBool(_key, dark);
  }
}
