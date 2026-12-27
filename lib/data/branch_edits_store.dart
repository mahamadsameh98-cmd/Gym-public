import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/branch_edits.dart';

/// The gym's own edits to its branches, kept on the device.
///
/// One row per branch, keyed by the branch id, holding only what the gym wrote:
/// a branch it never touched has no row and reads exactly as it was listed.
abstract class BranchEditsStore {
  Future<Map<String, BranchEdits>> read();

  Future<void> write(Map<String, BranchEdits> edits);
}

class MemoryBranchEditsStore implements BranchEditsStore {
  Map<String, BranchEdits> saved = <String, BranchEdits>{};

  @override
  Future<Map<String, BranchEdits>> read() async => saved;

  @override
  Future<void> write(Map<String, BranchEdits> edits) async => saved = edits;
}

class PrefsBranchEditsStore implements BranchEditsStore {
  static const String _key = 'gymreach.branch.edits.v1';

  @override
  Future<Map<String, BranchEdits>> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, BranchEdits>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return <String, BranchEdits>{
          for (final MapEntry<String, dynamic> e in decoded.entries)
            if (e.value is Map<String, dynamic>)
              e.key: BranchEdits.fromJson(e.value as Map<String, dynamic>),
        };
      }
    } on FormatException {
      return <String, BranchEdits>{};
    }
    return <String, BranchEdits>{};
  }

  @override
  Future<void> write(Map<String, BranchEdits> edits) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(<String, dynamic>{
        for (final MapEntry<String, BranchEdits> e in edits.entries)
          e.key: e.value.toJson(),
      }),
    );
  }
}
