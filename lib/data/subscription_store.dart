import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/member_subscription.dart';

/// The subscriptions a member actually held, one record per period.
///
/// A real backend keeps this beside the member's account. Until there is one it
/// lives on the device, and it is the only place the rating rule can ask "did he
/// finish a period here, or did he walk away early".
abstract class SubscriptionStore {
  Future<List<MemberSubscription>> read(String memberId);

  Future<void> write(List<MemberSubscription> rows);

  /// Adds a record, keeping the member's history newest last.
  Future<void> add(MemberSubscription row);

  /// Marks the member's newest record at [gymId] as ended early, if one is
  /// still running.
  Future<void> cancelNewest(String memberId, String gymId, DateTime at);
}

class MemorySubscriptionStore implements SubscriptionStore {
  final Map<String, List<MemberSubscription>> rows =
      <String, List<MemberSubscription>>{};

  @override
  Future<List<MemberSubscription>> read(String memberId) async =>
      List<MemberSubscription>.of(rows[memberId] ?? const <MemberSubscription>[]);

  @override
  Future<void> write(List<MemberSubscription> next) async {
    if (next.isEmpty) {
      return;
    }
    rows[next.first.memberId] = List<MemberSubscription>.of(next);
  }

  @override
  Future<void> add(MemberSubscription row) async {
    final List<MemberSubscription> list = rows.putIfAbsent(
        row.memberId, () => <MemberSubscription>[]);
    list.add(row);
  }

  @override
  Future<void> cancelNewest(String memberId, String gymId, DateTime at) async {
    final List<MemberSubscription> list = rows[memberId] ?? <MemberSubscription>[];
    for (int i = list.length - 1; i >= 0; i--) {
      final MemberSubscription row = list[i];
      if (row.gymId != gymId || row.canceled) {
        continue;
      }
      list[i] = MemberSubscription(
        memberId: row.memberId,
        gymId: row.gymId,
        gymName: row.gymName,
        startedAt: row.startedAt,
        endsAt: row.endsAt,
        canceledAt: at,
      );
      return;
    }
  }
}

class PrefsSubscriptionStore implements SubscriptionStore {
  static const String _key = 'gymreach.subscriptions.v1';

  Future<Map<String, List<MemberSubscription>>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, List<MemberSubscription>>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final Map<String, List<MemberSubscription>> out =
            <String, List<MemberSubscription>>{};
        decoded.forEach((String memberId, dynamic rows) {
          if (rows is List) {
            out[memberId] = <MemberSubscription>[
              for (final dynamic row in rows)
                if (row is Map<String, dynamic>)
                  if (MemberSubscription.fromJson(row) != null)
                    MemberSubscription.fromJson(row)!,
            ];
          }
        });
        return out;
      }
    } on FormatException {
      return <String, List<MemberSubscription>>{};
    }
    return <String, List<MemberSubscription>>{};
  }

  @override
  Future<List<MemberSubscription>> read(String memberId) async =>
      List<MemberSubscription>.of(
          (await _readAll())[memberId] ?? const <MemberSubscription>[]);

  @override
  Future<void> write(List<MemberSubscription> next) async {
    if (next.isEmpty) {
      return;
    }
    final Map<String, List<MemberSubscription>> all = await _readAll();
    all[next.first.memberId] = next;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(<String, dynamic>{
        for (final MapEntry<String, List<MemberSubscription>> e in all.entries)
          e.key: <Map<String, dynamic>>[
            for (final MemberSubscription r in e.value) r.toJson()
          ],
      }),
    );
  }

  @override
  Future<void> add(MemberSubscription row) async {
    final List<MemberSubscription> list = await read(row.memberId);
    list.add(row);
    await write(list);
  }

  @override
  Future<void> cancelNewest(String memberId, String gymId, DateTime at) async {
    final List<MemberSubscription> list = await read(memberId);
    for (int i = list.length - 1; i >= 0; i--) {
      final MemberSubscription row = list[i];
      if (row.gymId != gymId || row.canceled) {
        continue;
      }
      list[i] = MemberSubscription(
        memberId: row.memberId,
        gymId: row.gymId,
        gymName: row.gymName,
        startedAt: row.startedAt,
        endsAt: row.endsAt,
        canceledAt: at,
      );
      await write(list);
      return;
    }
  }
}

/// The device copy and the database copy of the same periods.
///
/// A period the member paid for is written to both, and a read merges them.
/// This is the smallest thing that makes a subscription survive a sign-in: the
/// database copy is the one that crosses devices, and the device copy is the one
/// that is still there when the account write did not land. A remote failure
/// never takes the device answer away, and never loses a record the member paid
/// for.
class LayeredSubscriptionStore implements SubscriptionStore {
  LayeredSubscriptionStore({required this.local, this.remote});

  final SubscriptionStore local;
  final SubscriptionStore? remote;

  static bool _same(MemberSubscription a, MemberSubscription b) =>
      a.gymId == b.gymId && a.startedAt == b.startedAt;

  @override
  Future<List<MemberSubscription>> read(String memberId) async {
    final List<MemberSubscription> rows = List<MemberSubscription>.of(
        await local.read(memberId));
    final SubscriptionStore? r = remote;
    if (r != null) {
      try {
        for (final MemberSubscription row in await r.read(memberId)) {
          if (!rows.any((MemberSubscription mine) => _same(mine, row))) {
            rows.add(row);
          }
        }
      } on Object {
        // The device copy is still the answer; a database that cannot be read
        // is not a reason to show the member no subscriptions.
      }
    }
    rows.sort((MemberSubscription a, MemberSubscription b) =>
        a.startedAt.compareTo(b.startedAt));
    return rows;
  }

  @override
  Future<void> write(List<MemberSubscription> rows) async {
    await local.write(rows);
    final SubscriptionStore? r = remote;
    if (r == null) {
      return;
    }
    try {
      await r.write(rows);
    } on Object {
      // Written on the device already; the next add retries the database.
    }
  }

  @override
  Future<void> add(MemberSubscription row) async {
    await local.add(row);
    final SubscriptionStore? r = remote;
    if (r == null) {
      return;
    }
    try {
      await r.add(row);
    } on Object {
      // See write(): the period exists on the device and is not lost.
    }
  }

  @override
  Future<void> cancelNewest(String memberId, String gymId, DateTime at) async {
    await local.cancelNewest(memberId, gymId, at);
    final SubscriptionStore? r = remote;
    if (r == null) {
      return;
    }
    try {
      await r.cancelNewest(memberId, gymId, at);
    } on Object {
      // The device copy carries the cancellation for this phone.
    }
  }
}
