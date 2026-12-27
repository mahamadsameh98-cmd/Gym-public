import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/admin_dashboard.dart';

/// What the onboarding asked, kept on the device.
///
/// The account itself is the authority for who he is; this is the little the
/// app needs before it can open on the right screen and order Explore around
/// what he cares about. Nothing here is a permission: choosing «بشتغل في
/// المجال» opens an application, and approval is what makes it true.
class OnboardingStore {
  static const String _key = 'forma.onboarding.v1';

  Future<Map<String, dynamic>> _read() async {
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

  Future<void> _write(Map<String, dynamic> value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(value));
  }

  /// Whether he has been through the questions, or skipped them.
  Future<bool> isDone() async => (await _read())['done'] == true;

  /// «عضو» or a provider kind he says he works in.
  Future<ProviderKind?> role() async {
    final Object? raw = (await _read())['role'];
    if (raw is! String) {
      return null;
    }
    for (final ProviderKind k in ProviderKind.values) {
      if (k.name == raw) {
        return k;
      }
    }
    return null;
  }

  /// The name other members see. Empty until he chooses one.
  Future<String> username() async {
    final Object? raw = (await _read())['username'];
    return raw is String ? raw : '';
  }

  /// His date of birth, as YYYY-MM-DD. Empty when he skipped the question.
  Future<String> birthdate() async {
    final Object? raw = (await _read())['birthdate'];
    return raw is String ? raw : '';
  }

  Future<String> city() async {
    final Object? raw = (await _read())['city'];
    return raw is String ? raw : '';
  }

  /// The kinds he wants to see first, in the order he picked them.
  Future<List<ProviderKind>> interests() async {
    final Object? raw = (await _read())['interests'];
    if (raw is! List) {
      return const <ProviderKind>[];
    }
    final List<ProviderKind> out = <ProviderKind>[];
    for (final Object? name in raw) {
      for (final ProviderKind k in ProviderKind.values) {
        if (k.name == name) {
          out.add(k);
        }
      }
    }
    return out;
  }

  Future<void> saveRole(ProviderKind? role) async {
    final Map<String, dynamic> v = await _read();
    v['role'] = role?.name;
    await _write(v);
  }

  Future<void> saveUsername(String username) async {
    final Map<String, dynamic> v = await _read();
    v['username'] = username.trim();
    await _write(v);
  }

  Future<void> saveBirthdate(DateTime? date) async {
    final Map<String, dynamic> v = await _read();
    if (date == null) {
      v.remove('birthdate');
    } else {
      v['birthdate'] = '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
    }
    await _write(v);
  }

  Future<void> saveCity(String city) async {
    final Map<String, dynamic> v = await _read();
    v['city'] = city.trim();
    await _write(v);
  }

  Future<void> saveInterests(List<ProviderKind> kinds) async {
    final Map<String, dynamic> v = await _read();
    v['interests'] = <String>[for (final ProviderKind k in kinds) k.name];
    await _write(v);
  }

  Future<void> finish() async {
    final Map<String, dynamic> v = await _read();
    v['done'] = true;
    await _write(v);
  }
}
