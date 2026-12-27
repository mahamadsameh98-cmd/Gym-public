import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_service.dart';

/// Who holds the owner role on this device.
///
/// A record, not a rule about an address. Typing an address never grants
/// anything: the record is written once, by the bootstrap below, and until it
/// exists no account on this device has owner powers. The address alone used to
/// be enough, which meant anyone who typed it with any password was the owner.
class OwnerRecord {
  static const String _key = 'gymreach.owner.v1';

  /// The account that owns this device, or null when nobody has claimed it.
  Future<String?> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? value = prefs.getString(_key);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return canonicalEmail(value);
  }

  Future<bool> isOwner(String email) async {
    final String? owner = await read();
    return owner != null && owner == canonicalEmail(email);
  }

  Future<void> set(String email) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, canonicalEmail(email));
  }

  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
