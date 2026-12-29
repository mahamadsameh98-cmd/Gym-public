/// The foods a member has taken off his list.
///
/// Kept as ids, so a table rebuild that renames a dish does not lose the choice,
/// and read through the same seam as the other device stores: local today, a
/// server would hold the same ids.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

abstract class FoodExclusionStore {
  Future<Set<String>> read();

  Future<void> write(Set<String> ids);
}

class MemoryFoodExclusionStore implements FoodExclusionStore {
  MemoryFoodExclusionStore([Set<String>? initial])
      : ids = <String>{...?initial};

  final Set<String> ids;

  @override
  Future<Set<String>> read() async => Set<String>.of(ids);

  @override
  Future<void> write(Set<String> next) async {
    ids
      ..clear()
      ..addAll(next);
  }
}

class PrefsFoodExclusionStore implements FoodExclusionStore {
  static const String _key = 'gymreach.food.exclusions.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  @override
  Future<Set<String>> read() => _serial<Set<String>>(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_key);
        if (raw == null || raw.isEmpty) {
          return <String>{};
        }
        try {
          return <String>{
            for (final dynamic id in jsonDecode(raw) as List<dynamic>)
              id as String,
          };
        } on FormatException {
          // A value we cannot read is not a list of foods: start clean rather
          // than fail every screen that asks.
          return <String>{};
        }
      });

  @override
  Future<void> write(Set<String> ids) => _serial<void>(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(ids.toList(growable: false)));
      });
}
