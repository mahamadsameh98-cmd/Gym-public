/// What the member ate today, kept as food ids and grams.
///
/// A logged meal stores what the table can look up later, not a copy of the
/// numbers: when a row's figures are corrected, yesterday's plate is corrected
/// with it instead of quietly disagreeing with the table it came from.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'food_item.dart';

class MealLogEntry {
  const MealLogEntry({
    required this.id,
    required this.foodId,
    required this.grams,
    required this.at,
  });

  factory MealLogEntry.fromJson(Map<String, dynamic> json) => MealLogEntry(
        id: json['id'] as String? ?? '',
        foodId: json['foodId'] as String? ?? '',
        grams: (json['grams'] as num?)?.toDouble() ?? 100,
        at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
      );

  final String id;
  final String foodId;
  final double grams;
  final DateTime at;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'foodId': foodId,
        'grams': grams,
        'at': at.toIso8601String(),
      };
}

/// A logged row with its numbers worked out from the table.
class LoggedFood {
  const LoggedFood({required this.entry, required this.item});

  final MealLogEntry entry;
  final FoodItem item;

  double get kcal => item.per100.scaled(entry.grams).kcal;

  FoodMacros get macros => item.per100.scaled(entry.grams);
}

/// One day's log, with the totals a member actually reads.
class MealLogDay {
  const MealLogDay({required this.rows});

  final List<LoggedFood> rows;

  double get kcal {
    double sum = 0;
    for (final LoggedFood row in rows) {
      sum += row.kcal;
    }
    return sum;
  }

  FoodMacros get macros {
    double kcal = 0;
    double protein = 0;
    double fat = 0;
    double carb = 0;
    double fiber = 0;
    for (final LoggedFood row in rows) {
      kcal += row.macros.kcal;
      protein += row.macros.protein;
      fat += row.macros.fat;
      carb += row.macros.carb;
      fiber += row.macros.fiber;
    }
    return FoodMacros(
      kcal: kcal,
      protein: protein,
      fat: fat,
      carb: carb,
      fiber: fiber,
    );
  }

  bool get isEmpty => rows.isEmpty;
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

abstract class MealLogStore {
  Future<List<MealLogEntry>> read(String memberId);

  Future<void> add(String memberId, MealLogEntry entry);

  Future<void> remove(String memberId, String entryId);
}

class MemoryMealLogStore implements MealLogStore {
  final Map<String, List<MealLogEntry>> rows = <String, List<MealLogEntry>>{};

  @override
  Future<List<MealLogEntry>> read(String memberId) async =>
      List<MealLogEntry>.of(rows[memberId] ?? const <MealLogEntry>[]);

  @override
  Future<void> add(String memberId, MealLogEntry entry) async =>
      (rows[memberId] ??= <MealLogEntry>[]).add(entry);

  @override
  Future<void> remove(String memberId, String entryId) async =>
      rows[memberId]?.removeWhere((MealLogEntry e) => e.id == entryId);
}

class PrefsMealLogStore implements MealLogStore {
  static const String _key = 'gymreach.food.meallog.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, dynamic>> _all() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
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
  Future<List<MealLogEntry>> read(String memberId) =>
      _serial<List<MealLogEntry>>(() async {
        final Map<String, dynamic> all = await _all();
        final Object? list = all[memberId];
        if (list is! List) {
          return <MealLogEntry>[];
        }
        return <MealLogEntry>[
          for (final dynamic row in list)
            if (row is Map<String, dynamic>) MealLogEntry.fromJson(row),
        ];
      });

  @override
  Future<void> add(String memberId, MealLogEntry entry) =>
      _serial<void>(() async {
        final Map<String, dynamic> all = await _all();
        final List<dynamic> list =
            (all[memberId] as List<dynamic>?) ?? <dynamic>[];
        list.add(entry.toJson());
        all[memberId] = list;
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(all));
      });

  @override
  Future<void> remove(String memberId, String entryId) =>
      _serial<void>(() async {
        final Map<String, dynamic> all = await _all();
        final List<dynamic> list =
            (all[memberId] as List<dynamic>?) ?? <dynamic>[];
        list.removeWhere((dynamic row) =>
            row is Map<String, dynamic> && row['id'] == entryId);
        all[memberId] = list;
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(all));
      });
}

/// Today's rows, resolved against the table. A row whose food is no longer in
/// the table is skipped rather than shown with a number nobody can trace.
MealLogDay todayFrom({
  required List<MealLogEntry> entries,
  required FoodTable table,
  DateTime? now,
}) {
  final DateTime day = now ?? DateTime.now();
  return MealLogDay(rows: <LoggedFood>[
    for (final MealLogEntry entry in entries)
      if (sameDay(entry.at, day) && table[entry.foodId] != null)
        LoggedFood(entry: entry, item: table[entry.foodId]!),
  ]);
}
