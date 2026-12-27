import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/membership_freeze.dart';

/// Device-local draft of each gym's freeze offer. A gym that never saved one
/// offers nothing, so no member sees a freeze control by default.
class FreezeStore {
  static String key(String gymId) => 'gymreach.freeze.policy.$gymId';
  Future<FreezePolicy> read(String gymId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key(gymId));
    if (raw == null || raw.isEmpty) return const FreezePolicy();
    try {
      final row = jsonDecode(raw) as Map<String, dynamic>;
      final max = row['maxDays'];
      return FreezePolicy(maxDays: max is int && max > 0 ? max : null);
    } catch (_) {
      return const FreezePolicy();
    }
  }

  /// Null max turns the offer off. Any other value is a positive whole number
  /// of days, which the screen checks before it gets here.
  Future<void> write(String gymId, int? maxDays) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
        key(gymId), jsonEncode(<String, Object?>{'maxDays': maxDays}));
    if (!ok) throw StateError('freeze policy not saved');
  }
}
