import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/member.dart';
import 'auth/auth_service.dart';

/// A member record per account, kept beside the account.
///
/// The mock used to hold ONE member, so two accounts shared a profile: signing
/// up with a new address changed the gym, the visits and the name under the
/// other account's feet. The record belongs to the account that signed in, so
/// it is stored by that account's address.
///
/// A real backend keys this by the account id on the server. Until then it is
/// local, like the accounts themselves.
abstract class MemberStore {
  Future<Member?> read(String email);

  Future<List<Member>> membersOnDevice();

  Future<void> write(String email, Member member);
}

class MemoryMemberStore implements MemberStore {
  final Map<String, Member> members = <String, Member>{};

  @override
  Future<Member?> read(String email) async => members[canonicalEmail(email)];

  @override
  Future<List<Member>> membersOnDevice() async => members.values.toList();

  @override
  Future<void> write(String email, Member member) async =>
      members[canonicalEmail(email)] = member;
}

class PrefsMemberStore implements MemberStore {
  static const String _key = 'gymreach.members.v1';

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
  Future<Member?> read(String email) async {
    final Map<String, dynamic> all = await _all();
    final Object? row = all[canonicalEmail(email)];
    if (row is! Map) {
      return null;
    }
    return Member.fromJson(row);
  }

  @override
  Future<List<Member>> membersOnDevice() async => (await _all())
      .values
      .whereType<Map<dynamic, dynamic>>()
      .map(Member.fromJson)
      .toList();

  @override
  Future<void> write(String email, Member member) async {
    final Map<String, dynamic> all = await _all();
    all[canonicalEmail(email)] = member.toJson();
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(all));
  }
}
