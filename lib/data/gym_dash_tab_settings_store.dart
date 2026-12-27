import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gym_dash_tab.dart';

/// The platform's tab settings, per gym, kept on the device in this build.
///
/// The same seam as the other stores: in production the owner writes this from
/// the admin side and the gym reads it; here it is local, and the gym cannot
/// write it. That asymmetry is the point: tab visibility is not the gym's
/// choice.
abstract class GymDashTabSettingsStore {
  Future<GymDashTabSettings> read(String gymId);

  /// Written by the platform only. No gym screen calls this.
  Future<void> write(String gymId, GymDashTabSettings settings);
}

class MemoryGymDashTabSettingsStore implements GymDashTabSettingsStore {
  final Map<String, GymDashTabSettings> rows = <String, GymDashTabSettings>{};

  @override
  Future<GymDashTabSettings> read(String gymId) async =>
      rows[gymId] ?? GymDashTabSettings.all;

  @override
  Future<void> write(String gymId, GymDashTabSettings settings) async =>
      rows[gymId] = settings;
}

class PrefsGymDashTabSettingsStore implements GymDashTabSettingsStore {
  static const String _key = 'gymreach.gym.tabs.v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<Map<String, dynamic>> _all() async {
    final SharedPreferences prefs = await _prefs;
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  @override
  Future<GymDashTabSettings> read(String gymId) async {
    final Map<String, dynamic> all = await _all();
    final Object? row = all[gymId];
    return row == null ? GymDashTabSettings.all : GymDashTabSettings.fromJson(row);
  }

  @override
  Future<void> write(String gymId, GymDashTabSettings settings) async {
    final Map<String, dynamic> all = await _all();
    all[gymId] = settings.toJson();
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(all));
  }
}
