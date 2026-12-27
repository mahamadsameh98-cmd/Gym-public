import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'auth/auth_service.dart';

/// Local attribution only. Local signup awards only. There is no redeemable wallet here.
class ReferralStore {
  static const _key = 'gymreach.referrals.v1';
  Future<void> _tail = Future<void>.value();
  static final _rng = Random.secure();
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  /// New codes carry the product's initials. Codes minted before the rename
  /// say GR, and people are holding them: both are accepted, only FR is made.
  static const String _prefix = 'FR';
  static final _valid = RegExp(r'^(FR|GR)-[A-HJ-NP-Z2-9]{8}$');
  static String normalize(String code) => code.trim().toUpperCase();
  static Uri link(String code) => Uri(
      scheme: 'gymreach',
      host: 'invite',
      queryParameters: {'code': normalize(code)});
  static String? fromLink(Uri? uri) {
    if (uri?.scheme != 'gymreach' ||
        uri?.host != 'invite' ||
        (uri?.path.isNotEmpty ?? true)) return null;
    final code = normalize(uri?.queryParameters['code'] ?? '');
    return _valid.hasMatch(code) ? code : null;
  }

  Future<T> _write<T>(T Function(Map<String, dynamic>) edit) {
    final next = _tail.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final data =
          jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
      final result = edit(data);
      if (!await prefs.setString(_key, jsonEncode(data)))
        throw const AuthFailure('مقدرناش نحفظ بيانات الدعوة على الجهاز.');
      return result;
    });
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Map<String, dynamic> _map(Map<String, dynamic> data, String name) =>
      (data[name] ??= <String, dynamic>{}) as Map<String, dynamic>;
  Future<String> codeFor(String email) => _write((data) {
        final key = canonicalEmail(email);
        final codes = _map(data, 'codes');
        return codes.putIfAbsent(key, () {
          String value;
          do {
            value =
                '$_prefix-${List.generate(8, (_) => _alphabet[_rng.nextInt(_alphabet.length)]).join()}';
          } while (codes.containsValue(value));
          return value;
        }) as String;
      });
  Future<void> validateNewAccount(String email, String code) => _write((data) {
        final key = canonicalEmail(email);
        final normalized = normalize(code);
        // A gym's share code is accepted on the same field: it attributes the
        // member to the gym, not to another member.
        if (_gymValid.hasMatch(normalized)) {
          final bool known = _map(data, 'gymCodes')
              .values
              .any((dynamic v) => v == normalized);
          if (!known) {
            throw const AuthFailure(
                'الكود مش معروف على الجهاز ده. تقدر تكمل من غيره.');
          }
          return;
        }
        if (!_valid.hasMatch(normalized))
          throw const AuthFailure('كود الدعوة مش بالشكل الصحيح.');
        final inviter = _map(data, 'codes')
            .entries
            .where((e) => e.value == normalized)
            .firstOrNull;
        if (inviter == null)
          throw const AuthFailure(
              'الكود مش معروف على الجهاز ده. تقدر تكمل من غيره.');
        if (inviter.key == key)
          throw const AuthFailure('ماينفعش تستخدم كودك لنفسك.');
        if (_map(data, 'signup')[key] != null)
          throw const AuthFailure('فرصة كود الدعوة كانت وقت أول تسجيل بس.');
      });
  /// A code entered after sign-up, from the onboarding. The rules are the ones
  /// the sign-up form used, with one difference: an account that signed up
  /// without a code can still take one, once.
  Future<void> applyLate(String email, String code) => _write((data) {
        final key = canonicalEmail(email);
        final normalized = normalize(code);
        final signup = _map(data, 'signup');
        final Object? already = signup[key];
        if (already is Map && '${already['code'] ?? ''}'.isNotEmpty) {
          throw const AuthFailure('فرصة كود الدعوة كانت مرة واحدة بس.');
        }
        if (_gymValid.hasMatch(normalized)) {
          final bool known =
              _map(data, 'gymCodes').values.any((dynamic v) => v == normalized);
          if (!known) {
            throw const AuthFailure(
                'الكود مش معروف على الجهاز ده. تقدر تكمل من غيره.');
          }
          signup[key] = <String, dynamic>{
            'code': normalized,
            'point': 1,
            'at': DateTime.now().toIso8601String(),
          };
          return;
        }
        if (!_valid.hasMatch(normalized)) {
          throw const AuthFailure('كود الدعوة مش بالشكل الصحيح.');
        }
        final inviter = _map(data, 'codes')
            .entries
            .where((e) => e.value == normalized)
            .firstOrNull;
        if (inviter == null) {
          throw const AuthFailure(
              'الكود مش معروف على الجهاز ده. تقدر تكمل من غيره.');
        }
        if (inviter.key == key) {
          throw const AuthFailure('ماينفعش تستخدم كودك لنفسك.');
        }
        signup[key] = <String, dynamic>{
          'code': normalized,
          'point': 1,
          'at': DateTime.now().toIso8601String(),
        };
      });

  Future<void> recordSignup(String email, String code) => _write((data) {
        final key = canonicalEmail(email);
        final normalized = normalize(code);
        final signup = _map(data, 'signup');
        if (signup.containsKey(key)) return;
        signup[key] = {
          'code': normalized,
          'point': normalized.isEmpty ? 0 : 1,
          'at': DateTime.now().toIso8601String()
        };
      });
  Future<List<DateTime?>> earningsFor(String email) async {
    final code = await codeFor(email);
    final prefs = await SharedPreferences.getInstance();
    final data =
        jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
    return _map(data, 'signup')
        .values
        .where((entry) =>
            entry is Map && entry['code'] == code && entry['point'] == 1)
        .map(
            (entry) => DateTime.tryParse((entry as Map)['at'] as String? ?? ''))
        .toList();
  }

  Future<int> pointsFor(String email) async =>
      (await earningsFor(email)).length;

  // ---- A gym's own share code -------------------------------------------
  //
  // A gym shares a code of its own. A member who signs up with it is
  // attributed to that gym, which then sees who used it and can give that
  // member points from the gym's own rules. The member's personal referral
  // code is a different thing and the two never mix.

  static final RegExp _gymValid = RegExp(r'^GY-[A-HJ-NP-Z2-9]{6}$');

  static bool isGymCode(String code) => _gymValid.hasMatch(normalize(code));

  /// The gym's code, made once and kept.
  Future<String> gymCodeFor(String gymId) => _write((data) {
        final codes = _map(data, 'gymCodes');
        return codes.putIfAbsent(gymId, () {
          String value;
          do {
            value =
                'GY-${List.generate(6, (_) => _alphabet[_rng.nextInt(_alphabet.length)]).join()}';
          } while (codes.containsValue(value));
          return value;
        }) as String;
      });

  Future<String?> gymIdForCode(String code) async {
    final normalized = normalize(code);
    final prefs = await SharedPreferences.getInstance();
    final data =
        jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
    for (final MapEntry<String, dynamic> e in _map(data, 'gymCodes').entries) {
      if (e.value == normalized) {
        return e.key;
      }
    }
    return null;
  }

  /// Records that this account joined with a gym's code.
  Future<void> recordGymSignup(String email, String code, String name) =>
      _write((data) {
        final key = canonicalEmail(email);
        final rows = (data['gymSignup'] ??= <dynamic>[]) as List<dynamic>;
        if (rows.any((dynamic r) =>
            r is Map && r['email'] == key && r['code'] == normalize(code))) {
          return;
        }
        rows.add(<String, dynamic>{
          'email': key,
          'name': name,
          'code': normalize(code),
          'points': 0,
          'at': DateTime.now().toIso8601String(),
        });
      });

  /// Everyone who joined with this gym's code, newest first.
  Future<List<Map<String, dynamic>>> gymSignups(String gymId) async {
    final code = await gymCodeFor(gymId);
    final prefs = await SharedPreferences.getInstance();
    final data =
        jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
    final rows = (data['gymSignup'] ?? <dynamic>[]) as List<dynamic>;
    final List<Map<String, dynamic>> mine = <Map<String, dynamic>>[
      for (final dynamic r in rows)
        if (r is Map && r['code'] == code)
          <String, dynamic>{
            'email': '${r['email']}',
            'name': '${r['name'] ?? ''}',
            'points': r['points'] is int ? r['points'] as int : 0,
            'at': '${r['at']}',
          },
    ];
    mine.sort((Map<String, dynamic> a, Map<String, dynamic> b) =>
        '${b['at']}'.compareTo('${a['at']}'));
    return mine;
  }

  /// Adds points to one member the gym's code brought in, and keeps the entry
  /// that made up the balance, so the member reads what happened rather than a
  /// number with no history behind it.
  Future<int> rewardGymSignup(String gymId, String email, int points) =>
      _write((data) {
        final code = normalize(_map(data, 'gymCodes')[gymId] as String? ?? '');
        final rows = (data['gymSignup'] ??= <dynamic>[]) as List<dynamic>;
        int total = 0;
        for (final dynamic r in rows) {
          if (r is Map && r['code'] == code && r['email'] == canonicalEmail(email)) {
            r['points'] = (r['points'] is int ? r['points'] as int : 0) + points;
            total = r['points'] as int;
          }
        }
        final entries = (data['gymPointEntries'] ??= <dynamic>[]) as List<dynamic>;
        entries.add(<String, dynamic>{
          'email': canonicalEmail(email),
          'gymId': gymId,
          'points': points,
          'at': DateTime.now().toIso8601String(),
        });
        return total;
      });

  /// Every points entry this member has from any gym, newest first.
  Future<List<Map<String, dynamic>>> gymPointEntries(String email) async {
    final prefs = await SharedPreferences.getInstance();
    final data =
        jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
    final rows = (data['gymPointEntries'] ?? <dynamic>[]) as List<dynamic>;
    final List<Map<String, dynamic>> mine = <Map<String, dynamic>>[
      for (final dynamic r in rows)
        if (r is Map && r['email'] == canonicalEmail(email))
          <String, dynamic>{
            'gymId': '${r['gymId']}',
            'points': r['points'] is int ? r['points'] as int : 0,
            'at': '${r['at']}',
          },
    ];
    mine.sort((Map<String, dynamic> a, Map<String, dynamic> b) =>
        '${b['at']}'.compareTo('${a['at']}'));
    return mine;
  }

  /// What a member has been given by the gym whose code he joined with.
  Future<int> gymPointsFor(String email) async {
    final prefs = await SharedPreferences.getInstance();
    final data =
        jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
    final rows = (data['gymSignup'] ?? <dynamic>[]) as List<dynamic>;
    int total = 0;
    for (final dynamic r in rows) {
      if (r is Map && r['email'] == canonicalEmail(email)) {
        total += r['points'] is int ? r['points'] as int : 0;
      }
    }
    return total;
  }
}
