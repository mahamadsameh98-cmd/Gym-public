import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gym_collection.dart';

/// Where the desk's collections and closed shifts live on the device.
abstract class GymCollectionStore {
  Future<List<GymCollection>> read();
  Future<void> write(List<GymCollection> rows);
  Future<List<ShiftSettlement>> readShifts();
  Future<void> writeShifts(List<ShiftSettlement> rows);
}

class MemoryGymCollectionStore implements GymCollectionStore {
  List<GymCollection> rows = <GymCollection>[];
  List<ShiftSettlement> shifts = <ShiftSettlement>[];

  @override
  Future<List<GymCollection>> read() async => rows;

  @override
  Future<void> write(List<GymCollection> next) async => rows = next;

  @override
  Future<List<ShiftSettlement>> readShifts() async => shifts;

  @override
  Future<void> writeShifts(List<ShiftSettlement> next) async => shifts = next;
}

class PrefsGymCollectionStore implements GymCollectionStore {
  static const String _rows = 'gymreach.gym.collections.v1';
  static const String _shifts = 'gymreach.gym.shifts.v1';

  @override
  Future<List<GymCollection>> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Object? decoded = _decode(prefs.getString(_rows));
    if (decoded is! List) {
      return <GymCollection>[];
    }
    return <GymCollection>[
      for (final Object? row in decoded)
        if (row is Map<String, dynamic>)
          if (GymCollection.fromJson(row) != null)
            GymCollection.fromJson(row)!,
    ];
  }

  @override
  Future<void> write(List<GymCollection> rows) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _rows, jsonEncode(rows.map((GymCollection r) => r.toJson()).toList()));
  }

  @override
  Future<List<ShiftSettlement>> readShifts() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Object? decoded = _decode(prefs.getString(_shifts));
    if (decoded is! List) {
      return <ShiftSettlement>[];
    }
    return <ShiftSettlement>[
      for (final Object? row in decoded)
        if (row is Map<String, dynamic>)
          ShiftSettlement(
            id: row['id'] as String? ?? '',
            gymId: row['gymId'] as String? ?? '',
            staffName: row['staffName'] as String? ?? '',
            declaredCash: row['declaredCash'] as int? ?? 0,
            recordedCash: row['recordedCash'] as int? ?? 0,
            at: DateTime.tryParse(row['at'] as String? ?? '') ?? DateTime.now(),
          ),
    ];
  }

  @override
  Future<void> writeShifts(List<ShiftSettlement> rows) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _shifts,
      jsonEncode(<Map<String, dynamic>>[
        for (final ShiftSettlement s in rows)
          <String, dynamic>{
            'id': s.id,
            'gymId': s.gymId,
            'staffName': s.staffName,
            'declaredCash': s.declaredCash,
            'recordedCash': s.recordedCash,
            'at': s.at.toIso8601String(),
          },
      ]),
    );
  }

  static Object? _decode(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }
}
