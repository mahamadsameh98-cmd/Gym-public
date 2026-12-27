import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'goal_engine.dart';

/// The answers he gave and the numbers the engine made from them.
///
/// Both are stored, not just the result: a corrected weight or a new scan has
/// to be able to recompute rather than freeze a target that was right in
/// December. The formula version travels with the result so a coefficient
/// change never silently rewrites a target somebody is already eating to.
class StoredGoal {
  const StoredGoal({
    required this.inputs,
    required this.result,
    required this.source,
    required this.version,
    required this.computedAt,
  });

  final GoalInputs inputs;
  final GoalResult result;

  /// Where the numbers came from, in his words: his answers, or a scan on a
  /// date. The screen prints this under the target.
  final String source;
  final String version;
  final DateTime computedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'weightKg': inputs.weightKg,
        'targetKg': inputs.targetKg,
        'heightCm': inputs.heightCm,
        'age': inputs.age,
        'sex': inputs.sex.name,
        'activity': inputs.activity.name,
        'goal': inputs.goal.name,
        'pace': inputs.pace.name,
        'bodyFatPercent': inputs.bodyFatPercent,
        'bmr': result.bmr,
        'maintenance': result.maintenance,
        'target': result.target,
        'proteinG': result.proteinG,
        'fatG': result.fatG,
        'carbG': result.carbG,
        'capped': result.capped,
        'formula': result.formula,
        'source': source,
        'version': version,
        'computedAt': computedAt.toIso8601String(),
      };

  static StoredGoal? fromJson(Map<String, dynamic> row) {
    try {
      final GoalInputs inputs = GoalInputs(
        weightKg: (row['weightKg'] as num).toDouble(),
        heightCm: (row['heightCm'] as num).toDouble(),
        age: (row['age'] as num).toInt(),
        sex: GoalSex.values.firstWhere((GoalSex s) => s.name == row['sex']),
        activity: GoalActivity.values
            .firstWhere((GoalActivity a) => a.name == row['activity']),
        goal: GoalKind.values.firstWhere((GoalKind g) => g.name == row['goal']),
        pace: GoalPace.values.firstWhere((GoalPace p) => p.name == row['pace']),
        bodyFatPercent: (row['bodyFatPercent'] as num?)?.toDouble(),
        targetKg: (row['targetKg'] as num?)?.toDouble(),
      );
      final GoalResult result = GoalResult(
        bmr: (row['bmr'] as num).toInt(),
        maintenance: (row['maintenance'] as num).toInt(),
        target: (row['target'] as num).toInt(),
        proteinG: (row['proteinG'] as num).toInt(),
        fatG: (row['fatG'] as num).toInt(),
        carbG: (row['carbG'] as num).toInt(),
        capped: row['capped'] as bool? ?? false,
        formula: row['formula'] as String? ?? '',
        usedLeanMass: (row['bodyFatPercent'] as num?) != null,
      );
      return StoredGoal(
        inputs: inputs,
        result: result,
        source: row['source'] as String? ?? '',
        version: row['version'] as String? ?? GoalResult.version,
        computedAt:
            DateTime.tryParse(row['computedAt'] as String? ?? '') ??
                DateTime.now(),
      );
    } on Object {
      return null;
    }
  }
}

abstract class GoalStore {
  Future<StoredGoal?> read();

  Future<void> write(StoredGoal goal);

  Future<void> clear();
}

class PrefsGoalStore implements GoalStore {
  static const String _key = 'gymreach.goal.v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<StoredGoal?> read() async {
    final SharedPreferences prefs = await _prefs;
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return StoredGoal.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> write(StoredGoal goal) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(goal.toJson()));
  }

  @override
  Future<void> clear() async {
    final SharedPreferences prefs = await _prefs;
    await prefs.remove(_key);
  }
}

/// The store a test or a demo run keeps in memory.
class MemoryGoalStore implements GoalStore {
  StoredGoal? _goal;

  @override
  Future<StoredGoal?> read() async => _goal;

  @override
  Future<void> write(StoredGoal goal) async => _goal = goal;

  @override
  Future<void> clear() async => _goal = null;
}
