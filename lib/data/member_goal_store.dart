import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What the member is working towards.
///
/// Two numbers, his own: the weight he wants to reach and the muscle he wants
/// to reach. Nothing here is derived from his readings, and nothing is filled
/// in for him: a dashboard that invented a target would be telling him he is
/// behind a goal he never set.
class MemberGoal {
  const MemberGoal({this.targetWeight, this.targetMuscle});

  /// Kilograms.
  final double? targetWeight;

  /// Kilograms of skeletal muscle.
  final double? targetMuscle;

  bool get isEmpty => targetWeight == null && targetMuscle == null;

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (targetWeight != null) 'weight': targetWeight,
        if (targetMuscle != null) 'muscle': targetMuscle,
      };

  static MemberGoal fromJson(Object? json) {
    if (json is! Map) {
      return const MemberGoal();
    }
    final Object? w = json['weight'];
    final Object? m = json['muscle'];
    return MemberGoal(
      targetWeight: w is num ? w.toDouble() : null,
      targetMuscle: m is num ? m.toDouble() : null,
    );
  }
}

abstract class MemberGoalStore {
  Future<MemberGoal> read(String memberId);

  Future<void> write(String memberId, MemberGoal goal);
}

class MemoryMemberGoalStore implements MemberGoalStore {
  final Map<String, MemberGoal> rows = <String, MemberGoal>{};

  @override
  Future<MemberGoal> read(String memberId) async =>
      rows[memberId] ?? const MemberGoal();

  @override
  Future<void> write(String memberId, MemberGoal goal) async =>
      rows[memberId] = goal;
}

class PrefsMemberGoalStore implements MemberGoalStore {
  static const String _key = 'gymreach.member.goal.v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<Map<String, dynamic>> _all() async {
    final SharedPreferences prefs = await _prefs;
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
  Future<MemberGoal> read(String memberId) async {
    final Map<String, dynamic> all = await _all();
    return MemberGoal.fromJson(all[memberId]);
  }

  @override
  Future<void> write(String memberId, MemberGoal goal) async {
    final Map<String, dynamic> all = await _all();
    all[memberId] = goal.toJson();
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(all));
  }
}
