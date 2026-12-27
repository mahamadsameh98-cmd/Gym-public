import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// When the full-screen ad is allowed to open, counted per account on the
/// device.
///
/// One interval, in one place: the ad opens on every Nth app open for an
/// account, and the number is a setting rather than a constant buried in the
/// screen that shows it.
class AdRevealStore {
  AdRevealStore({this.intervalOverride});

  /// The default the parent asked for: once every three or four opens.
  static const int defaultInterval = 3;

  static const String _opensKey = 'gymreach.ads.opens.v1';
  static const String _intervalKey = 'gymreach.ads.interval.v1';

  /// A test or a preview can pin the interval without touching the device.
  final int? intervalOverride;

  /// The interval in use right now: the override, else the saved setting, else
  /// the default.
  Future<int> interval() async {
    if (intervalOverride != null) {
      return intervalOverride!;
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int saved = prefs.getInt(_intervalKey) ?? defaultInterval;
    return saved < 1 ? defaultInterval : saved;
  }

  Future<void> setInterval(int opens) async {
    if (opens < 1) {
      throw ArgumentError.value(opens, 'opens', 'the interval is at least one');
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_intervalKey, opens);
  }

  Future<Map<String, int>> _readOpens() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_opensKey);
    if (raw == null || raw.isEmpty) {
      return <String, int>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return <String, int>{
          for (final MapEntry<String, dynamic> e in decoded.entries)
            if (e.value is int) e.key: e.value as int,
        };
      }
    } on FormatException {
      return <String, int>{};
    }
    return <String, int>{};
  }

  Future<int> opens(String account) async =>
      (await _readOpens())[account] ?? 0;

  /// Counts one app open for this account and answers whether the ad opens
  /// with it. The counter is kept rather than reset, so the interval holds
  /// across restarts instead of firing on the first open after every launch.
  Future<bool> noteOpen(String account) async {
    final int every = await interval();
    final Map<String, int> all = await _readOpens();
    final int count = (all[account] ?? 0) + 1;
    all[account] = count;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_opensKey, jsonEncode(all));
    return shouldReveal(opens: count, interval: every);
  }

  /// The rule itself, away from storage so it can be read and tested on its
  /// own: the ad opens on the interval's own open, not before.
  static bool shouldReveal({required int opens, required int interval}) =>
      interval > 0 && opens > 0 && opens % interval == 0;

  Future<void> reset(String account) async {
    final Map<String, int> all = await _readOpens();
    all.remove(account);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_opensKey, jsonEncode(all));
  }
}
