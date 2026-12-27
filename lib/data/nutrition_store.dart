import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_log.dart';
import '../models/measurements.dart';

/// The nutrition records the member and the nutritionist write, kept on the
/// device so they are still there after the app is closed.
///
/// The same mechanism the branches, the prices and the hours already use: one
/// key, JSON, read once on launch and written on every change. It is not the
/// server and it does not pretend to be - a second phone sees none of it - but
/// it turns a demo that forgets everything into one that remembers, which is
/// what a person handing their phone to someone else actually notices.
class NutritionStore {
  static const String _entriesKey = 'gymreach.nutrition.entries.v1';
  static const String _mealsKey = 'gymreach.nutrition.mealsdone.v1';
  static const String _weeksKey = 'gymreach.nutrition.weeks.v1';
  static const String _flagsKey = 'gymreach.nutrition.flags.v1';
  static const String _goalKey = 'gymreach.nutrition.goal.v1';

  Future<T> _serial<T>(Future<T> Function() action) => action();

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  /// The member's own food entries, newest last. Null when nothing was ever
  /// written, so the caller can tell "never opened" from "emptied".
  Future<List<FoodLogEntry>?> readEntries() async {
    final String? raw = (await _prefs).getString(_entriesKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return null;
      }
      return <FoodLogEntry>[
        for (final Object? row in decoded)
          if (row is Map<String, dynamic>)
            FoodLogEntry(
              id: row['id'] as String? ?? '',
              day: row['day'] as String? ?? '',
              meal: row['meal'] as String? ?? '',
              what: row['what'] as String? ?? '',
              portion: row['portion'] as String? ?? '',
              note: row['note'] as String? ?? '',
              kcal: row['kcal'] is int ? row['kcal'] as int : 0,
            ),
      ];
    } on FormatException {
      return null;
    }
  }

  Future<void> writeEntries(List<FoodLogEntry> rows) async {
    await _serial(() async {
      await (await _prefs).setString(
        _entriesKey,
        jsonEncode(<Map<String, Object?>>[
          for (final FoodLogEntry e in rows)
            <String, Object?>{
              'id': e.id,
              'day': e.day,
              'meal': e.meal,
              'what': e.what,
              'portion': e.portion,
              'note': e.note,
              'kcal': e.kcal,
            },
        ]),
      );
    });
  }

  /// Which meals the member ticked off, as `mealId` to done.
  Future<Map<String, bool>> readMealsDone() async {
    final String? raw = (await _prefs).getString(_mealsKey);
    if (raw == null || raw.isEmpty) {
      return <String, bool>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, bool>{};
      }
      return <String, bool>{
        for (final MapEntry<String, dynamic> e in decoded.entries)
          if (e.value is bool) e.key: e.value as bool,
      };
    } on FormatException {
      return <String, bool>{};
    }
  }

  Future<void> writeMealsDone(Map<String, bool> done) async {
    await _serial(() async {
      await (await _prefs).setString(_mealsKey, jsonEncode(done));
    });
  }

  /// The member's measurements, week by week, oldest first.
  Future<List<MeasurementWeek>?> readWeeks() async {
    final String? raw = (await _prefs).getString(_weeksKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return null;
      }
      final List<MeasurementWeek> out = <MeasurementWeek>[];
      for (final Object? row in decoded) {
        if (row is! Map<String, dynamic>) {
          continue;
        }
        final Object? values = row['values'];
        final Map<MeasurePoint, double> points = <MeasurePoint, double>{};
        if (values is Map<String, dynamic>) {
          values.forEach((String name, dynamic v) {
            final MeasurePoint? point = MeasurePoint.values
                .where((MeasurePoint p) => p.name == name)
                .firstOrNull;
            if (point != null && v is num) {
              points[point] = v.toDouble();
            }
          });
        }
        out.add(MeasurementWeek(
          label: row['label'] as String? ?? '',
          date: row['date'] as String? ?? '',
          values: points,
        ));
      }
      return out;
    } on FormatException {
      return null;
    }
  }

  Future<void> writeWeeks(List<MeasurementWeek> weeks) async {
    await _serial(() async {
      await (await _prefs).setString(
        _weeksKey,
        jsonEncode(<Map<String, Object?>>[
          for (final MeasurementWeek w in weeks)
            <String, Object?>{
              'label': w.label,
              'date': w.date,
              'values': <String, double>{
                for (final MapEntry<MeasurePoint, double> e
                    in w.values.entries)
                  e.key.name: e.value,
              },
            },
        ]),
      );
    });
  }

  /// The nutritionist's flags, by member id: reminded, reviewed, and so on.
  Future<Map<String, bool>> readFlags() async {
    final String? raw = (await _prefs).getString(_flagsKey);
    if (raw == null || raw.isEmpty) {
      return <String, bool>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, bool>{};
      }
      return <String, bool>{
        for (final MapEntry<String, dynamic> e in decoded.entries)
          if (e.value is bool) e.key: e.value as bool,
      };
    } on FormatException {
      return <String, bool>{};
    }
  }

  Future<void> writeFlags(Map<String, bool> flags) async {
    await _serial(() async {
      await (await _prefs).setString(_flagsKey, jsonEncode(flags));
    });
  }

  Future<String?> readGoal() async => (await _prefs).getString(_goalKey);

  Future<void> writeGoal(String goal) async {
    await _serial(() async {
      await (await _prefs).setString(_goalKey, goal);
    });
  }
}
