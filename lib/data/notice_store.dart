import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_notice.dart';

/// Device-only history. Ordered reads and writes avoid lost read states when
/// separate in-app events arrive together. Source records remain authoritative.
class NoticeStore {
  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  String _key(NoticeScope scope) => 'gymreach.inbox.v1.${scope.key}';

  List<AppNotice> _read(SharedPreferences prefs, NoticeScope scope) {
    final String? raw = prefs.getString(_key(scope));
    if (raw == null) return <AppNotice>[];
    return (jsonDecode(raw) as List<dynamic>)
        .map((dynamic row) => AppNotice.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<List<AppNotice>> list(NoticeScope scope) => _serial(() async {
        final rows = _read(await SharedPreferences.getInstance(), scope);
        rows.sort((a, b) => b.at.compareTo(a.at));
        return rows;
      });

  Future<void> add(NoticeScope scope, AppNotice notice) => _serial(() async {
        final prefs = await SharedPreferences.getInstance();
        final rows = _read(prefs, scope);
        if (rows.any((row) => row.id == notice.id)) return;
        rows.insert(0, notice);
        await prefs.setString(_key(scope), jsonEncode(rows));
      });

  Future<void> markRead(NoticeScope scope, String id) => _serial(() async {
        final prefs = await SharedPreferences.getInstance();
        final rows = _read(prefs, scope);
        final index = rows.indexWhere((row) => row.id == id && !row.read);
        if (index < 0) return;
        rows[index] = rows[index].asRead();
        await prefs.setString(_key(scope), jsonEncode(rows));
      });
}
