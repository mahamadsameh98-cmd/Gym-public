import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gym_coupon.dart';

/// The discount codes a gym writes, kept on the device.
///
/// The same seam as the offers and ads stores: these records are the gym's own
/// and would be server-side in production, where the usage count would be
/// enforced by the same write that creates the booking.
class GymCouponStore {
  static const String _key = 'gymreach.gym.coupons.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, List<GymCoupon>>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, List<GymCoupon>>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final Map<String, List<GymCoupon>> out = <String, List<GymCoupon>>{};
        decoded.forEach((String gymId, dynamic rows) {
          if (rows is! List) {
            return;
          }
          out[gymId] = <GymCoupon>[
            for (final dynamic row in rows)
              if (row is Map<String, dynamic>)
                if (GymCoupon.fromJson(row) != null) GymCoupon.fromJson(row)!,
          ];
        });
        return out;
      }
    } on FormatException {
      return <String, List<GymCoupon>>{};
    }
    return <String, List<GymCoupon>>{};
  }

  Future<void> _writeAll(Map<String, List<GymCoupon>> all) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(<String, dynamic>{
        for (final MapEntry<String, List<GymCoupon>> e in all.entries)
          e.key: <Map<String, dynamic>>[
            for (final GymCoupon c in e.value) c.toJson(),
          ],
      }),
    );
  }

  /// This gym's codes, newest first.
  Future<List<GymCoupon>> read(String gymId) => _serial(() async {
        final Map<String, List<GymCoupon>> all = await _readAll();
        final List<GymCoupon> mine = List<GymCoupon>.of(
            all[gymId] ?? const <GymCoupon>[]);
        mine.sort((GymCoupon a, GymCoupon b) => b.createdAt.compareTo(a.createdAt));
        return mine;
      });

  /// Adds a code. A code that is already this gym's is refused rather than
  /// written twice: two rows with one code would split its uses in two.
  Future<void> create(GymCoupon coupon) => _serial(() async {
        final Map<String, List<GymCoupon>> all = await _readAll();
        final List<GymCoupon> mine =
            List<GymCoupon>.of(all[coupon.gymId] ?? const <GymCoupon>[]);
        final String code = normalizeCouponCode(coupon.code);
        if (mine.any((GymCoupon c) => c.code == code)) {
          throw StateError('الكود ده موجود بالفعل في الجيم ده.');
        }
        mine.add(coupon);
        all[coupon.gymId] = mine;
        await _writeAll(all);
      });

  /// The code as this gym wrote it, or null. A code from another gym is null
  /// here even when it exists somewhere else: a code belongs to one gym.
  Future<GymCoupon?> find(String gymId, String code) => _serial(() async {
        final Map<String, List<GymCoupon>> all = await _readAll();
        final String wanted = normalizeCouponCode(code);
        for (final GymCoupon c in all[gymId] ?? const <GymCoupon>[]) {
          if (c.code == wanted) {
            return c;
          }
        }
        return null;
      });

  /// Spends one use. Returns the updated code, or null when the code has no
  /// uses left or is not this gym's.
  Future<GymCoupon?> consume(String gymId, String id) => _serial(() async {
        final Map<String, List<GymCoupon>> all = await _readAll();
        final List<GymCoupon> mine =
            List<GymCoupon>.of(all[gymId] ?? const <GymCoupon>[]);
        for (int i = 0; i < mine.length; i++) {
          if (mine[i].id != id) {
            continue;
          }
          if (mine[i].isSpent) {
            return null;
          }
          final GymCoupon spent = mine[i].withUse();
          mine[i] = spent;
          all[gymId] = mine;
          await _writeAll(all);
          return spent;
        }
        return null;
      });
}
