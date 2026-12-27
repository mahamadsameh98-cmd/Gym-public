import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/money.dart';
import '../models/platform_settings.dart';

/// The platform owner's commission settings, kept on the device.
///
/// The owner sets them from the platform settings; every charge reads them from
/// here, so the fee on a subscription, a coach session or a nutrition plan is
/// the same arithmetic with the same numbers. A server would hold this row and
/// hand it to the payment seam.
abstract class PlatformFeesStore {
  Future<PlatformSettings?> read();

  Future<void> write(PlatformSettings settings);
}

class MemoryPlatformFeesStore implements PlatformFeesStore {
  PlatformSettings? saved;

  @override
  Future<PlatformSettings?> read() async => saved;

  @override
  Future<void> write(PlatformSettings settings) async => saved = settings;
}

class PrefsPlatformFeesStore implements PlatformFeesStore {
  static const String _key = 'gymreach.platform.fees.v1';

  @override
  Future<PlatformSettings?> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PlatformSettings.fromJson(decoded);
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  @override
  Future<void> write(PlatformSettings settings) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(settings.toJson()));
  }
}
