import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/moderation.dart';

class ModerationNotice implements Exception {
  const ModerationNotice(this.message);
  final String message;
}

/// Device-local moderation, serialized so two writes cannot interleave.
class ModerationStore {
  ModerationStore({required this.actor, required this.isOwner});
  final Future<String?> Function() actor;
  final Future<bool> Function() isOwner;
  static const key = 'gymreach.moderation.v1';
  Future<void> _tail = Future<void>.value();

  Future<T> _enter<T>(
      Future<T> Function(String me, Map<String, dynamic> data) run,
      {bool write = false}) {
    final future = _tail.then((_) async {
      final me = await actor();
      if (me == null) throw const ModerationNotice('سجّل دخول الأول.');
      final prefs = await SharedPreferences.getInstance();
      final data =
          jsonDecode(prefs.getString(key) ?? '{}') as Map<String, dynamic>;
      final result = await run(me, data);
      final after = await actor();
      if (after != me) {
        throw const ModerationNotice('الحساب اتغيّر. افتح الصفحة تاني.');
      }
      if (write && !await prefs.setString(key, jsonEncode(data))) {
        throw const ModerationNotice('التغيير ما اتحفظش.');
      }
      return result;
    });
    _tail = future.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return future;
  }

  List<dynamic> _list(Map<String, dynamic> data, String name) =>
      (data[name] ??= <dynamic>[]) as List<dynamic>;

  Map<String, dynamic> _blocks(Map<String, dynamic> data) =>
      (data['blocks'] ??= <String, dynamic>{}) as Map<String, dynamic>;

  /// Any signed-in member may report. It never blocks and never touches the
  /// reported account.
  Future<void> report({
    required String targetId,
    required String targetName,
    required String reason,
    String groupId = '',
  }) =>
      _enter((me, data) async {
        if (targetId == me) throw const ModerationNotice('مش هتبلّغ عن نفسك.');
        final text = reason.trim();
        if (text.isEmpty) throw const ModerationNotice('اكتب سبب البلاغ.');
        _list(data, 'reports').add(<String, Object?>{
          'id': 'rep-${DateTime.now().microsecondsSinceEpoch}',
          'reporter': me,
          'target': targetId,
          'name': targetName,
          'reason': text,
          'groupId': groupId,
          'at': DateTime.now().toIso8601String(),
          'status': ReportStatus.open.name,
        });
      }, write: true);

  Future<List<MemberReport>> queue() => _enter((me, data) async {
        if (!await isOwner()) {
          throw const ModerationNotice('قائمة البلاغات للإدارة.');
        }
        return <MemberReport>[
          for (final dynamic row in _list(data, 'reports'))
            MemberReport(
              id: row['id'] as String,
              reporterId: row['reporter'] as String,
              targetId: row['target'] as String,
              targetName: row['name'] as String,
              reason: row['reason'] as String,
              at: DateTime.parse(row['at'] as String),
              groupId: (row['groupId'] as String?) ?? '',
              status: ReportStatus.values
                  .firstWhere((ReportStatus s) => s.name == row['status']),
            ),
        ];
      });

  Future<void> review(String reportId, ReportStatus status) =>
      _enter((me, data) async {
        if (!await isOwner()) throw const ModerationNotice('المراجعة للإدارة.');
        for (final dynamic row in _list(data, 'reports')) {
          if (row['id'] == reportId) row['status'] = status.name;
        }
      }, write: true);

  /// Owner-only, app-wide, with a reason. Reversible, and the account is kept.
  Future<void> blockAccount({
    required String accountId,
    required String accountName,
    required String reason,
  }) =>
      _enter((me, data) async {
        if (!await isOwner()) {
          throw const ModerationNotice('الإيقاف لصاحب المنصة.');
        }
        final text = reason.trim();
        if (text.isEmpty) throw const ModerationNotice('اكتب سبب الإيقاف.');
        _blocks(data)[accountId] = <String, Object?>{
          'name': accountName,
          'reason': text,
          'at': DateTime.now().toIso8601String(),
        };
      }, write: true);

  Future<void> unblockAccount(String accountId) => _enter((me, data) async {
        if (!await isOwner()) {
          throw const ModerationNotice('فك الإيقاف لصاحب المنصة.');
        }
        _blocks(data).remove(accountId);
      }, write: true);

  Future<List<AccountBlock>> blockedAccounts() => _enter((me, data) async {
        if (!await isOwner()) {
          throw const ModerationNotice('قائمة الإيقاف للإدارة.');
        }
        return <AccountBlock>[
          for (final MapEntry<String, dynamic> e in _blocks(data).entries)
            AccountBlock(
              accountId: e.key,
              accountName: (e.value as Map)['name'] as String,
              reason: (e.value as Map)['reason'] as String,
              at: DateTime.parse((e.value as Map)['at'] as String),
            ),
        ];
      });

  Future<bool> isBlocked(String accountId) => _enter((me, data) async {
        return _blocks(data).containsKey(accountId);
      });

  /// A personal block is reciprocal and private: it hides the two from each
  /// other and changes nothing for anybody else.
  Future<void> blockPerson(String otherId) => _enter((me, data) async {
        if (otherId == me) throw const ModerationNotice('مش هتحظر نفسك.');
        final rows = _list(data, 'personal');
        if (rows.any((dynamic r) => r['by'] == me && r['other'] == otherId)) {
          return;
        }
        rows.add(<String, Object?>{
          'by': me,
          'other': otherId,
          'at': DateTime.now().toIso8601String(),
        });
      }, write: true);

  /// Removes only this member's own block. A block the other person set is
  /// theirs and stays until they remove it.
  Future<void> unblockPerson(String otherId) => _enter((me, data) async {
        _list(data, 'personal')
            .removeWhere((dynamic r) => r['by'] == me && r['other'] == otherId);
      }, write: true);

  /// The accounts this member personally blocked, for Settings.
  Future<List<PersonalBlock>> myBlockedPeople() => _enter((me, data) async {
        return <PersonalBlock>[
          for (final dynamic r in _list(data, 'personal'))
            if (r['by'] == me)
              PersonalBlock(
                by: r['by'] as String,
                other: r['other'] as String,
                at: DateTime.parse(r['at'] as String),
              ),
        ];
      });

  Future<List<PersonalBlock>> personalBlocks() => _enter((me, data) async {
        return <PersonalBlock>[
          for (final dynamic r in _list(data, 'personal'))
            PersonalBlock(
              by: r['by'] as String,
              other: r['other'] as String,
              at: DateTime.parse(r['at'] as String),
            ),
        ];
      });

  /// The one place that decides whether a message is hidden from a viewer.
  Future<bool> hides(String viewer, String author) async {
    final blocks = await personalBlocks();
    return blocks.any((PersonalBlock b) => b.hides(viewer, author));
  }
}
