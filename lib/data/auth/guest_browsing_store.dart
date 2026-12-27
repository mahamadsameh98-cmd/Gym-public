import 'package:shared_preferences/shared_preferences.dart';

/// Remembers, on this device, that a stranger chose to look around before he
/// had an account.
///
/// A man who looked at gyms last night should open the app tonight where he
/// left off, not on a welcome screen asking him to start again. The flag is
/// only ever a way into the lists: it grants nothing, it is cleared the moment
/// he signs in, and nothing is written under it.
class GuestBrowsingStore {
  const GuestBrowsingStore();

  static const String _key = 'guest_browsing';

  Future<bool> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? false;
  }

  Future<void> remember() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }

  /// Called on every sign-in and on a sign-out that lands on the welcome
  /// screen, so the flag never outlives the guest it belonged to.
  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
