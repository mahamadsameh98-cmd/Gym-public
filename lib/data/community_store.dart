import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/community_group.dart';

/// Device-only mock. Actor resolution and scope checks live here, not in UI.
class CommunityStore {
  CommunityStore(this.actor, this.eligible);
  final Future<GroupAuthority?> Function() actor;
  final Future<bool> Function(
      CommunityScope scope, String scopeId, String memberId) eligible;
  static const key = 'gymreach.community.v1';
  static Future<void> _tail = Future<void>.value();
  static const icons = <String>{'training', 'team', 'gym', 'chat'};

  Future<T> _enter<T>(
      Future<T> Function(GroupAuthority, Map<String, dynamic>) run,
      {bool write = false}) {
    final future = _tail.then((_) async {
      final who = await actor();
      if (who == null) throw const GroupNotice('سجّل دخول الأول.');
      final prefs = await SharedPreferences.getInstance();
      final data =
          jsonDecode(prefs.getString(key) ?? '{}') as Map<String, dynamic>;
      final result = await run(who, data);
      final after = await actor();
      if (after?.memberId != who.memberId)
        throw const GroupNotice('الحساب اتغيّر. افتح الصفحة تاني.');
      if (write && !await prefs.setString(key, jsonEncode(data)))
        throw const GroupNotice('التغيير ما اتحفظش.');
      return result;
    });
    _tail = future.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return future;
  }

  Map<String, dynamic> _map(Map<String, dynamic> source, String key) =>
      (source[key] ??= <String, dynamic>{}) as Map<String, dynamic>;
  Map<String, dynamic> _rows(Map<String, dynamic> data) => _map(data, 'groups');
  Map<String, dynamic> _row(Map<String, dynamic> data, String id) =>
      (_rows(data)[id] as Map<String, dynamic>?) ??
      (throw const GroupNotice('الجروب مش موجود.'));
  CommunityScope _scope(Map<String, dynamic> row) =>
      CommunityScope.values.byName(row['scope'] as String);
  Map<String, dynamic> _members(Map<String, dynamic> row) =>
      _map(row, 'members');
  GroupDecision _status(Map<String, dynamic> row, String member) {
    final request = _members(row)[member] as Map<String, dynamic>?;
    return request == null
        ? GroupDecision.none
        : GroupDecision.values.byName(request['state'] as String);
  }

  bool _hasScope(GroupAuthority who, Map<String, dynamic> data,
      CommunityScope scope, String id) {
    if (scope != who.providerScope || !who.allowedScopeIds.contains(id))
      return false;
    final grants = _map(data, 'grants');
    return grants[who.providerId] == id;
  }

  bool _manage(
      GroupAuthority who, Map<String, dynamic> data, Map<String, dynamic> row) {
    if (who.owner) return true;
    if (row['suspended'] == true) return false;
    if (row['owner'] == who.memberId)
      return _hasScope(who, data, _scope(row), row['scopeId'] as String);
    return row['moderator'] == who.memberId &&
        _status(row, who.memberId) == GroupDecision.approved;
  }

  CommunityGroup _view(GroupAuthority who, Map<String, dynamic> data, String id,
          Map<String, dynamic> row) =>
      CommunityGroup(
          id: id,
          name: row['name'] as String,
          icon: row['icon'] as String,
          scope: _scope(row),
          scopeId: row['scopeId'] as String,
          ownerId: row['owner'] as String,
          canManage: _manage(who, data, row),
          suspended: row['suspended'] == true,
          join: _status(row, who.memberId),
          memberCount: _members(row)
              .values
              .where((a) => (a as Map)['state'] == 'approved')
              .length);
  Future<List<CommunityGroup>> list({String search = ''}) =>
      _enter((who, data) async {
        final found = <CommunityGroup>[];
        for (final e in _rows(data).entries) {
          final row = e.value as Map<String, dynamic>;
          if (!(row['name'] as String)
              .toLowerCase()
              .contains(search.trim().toLowerCase())) continue;
          if (_manage(who, data, row) ||
              (row['suspended'] != true &&
                  who.premium &&
                  await eligible(
                      _scope(row), row['scopeId'] as String, who.memberId)))
            found.add(_view(who, data, e.key, row));
        }
        return found;
      });
  Future<String?> creationScope() => _enter((who, data) async {
        if (who.owner) return '';
        final id = _map(data, 'grants')[who.providerId] as String?;
        return id != null &&
                who.providerScope != null &&
                _hasScope(who, data, who.providerScope!, id)
            ? id
            : null;
      });
  Future<bool> canCreate() => _enter((who, data) async =>
      who.owner ||
      who.allowedScopeIds
          .any((id) => _hasScope(who, data, who.providerScope!, id)));
  Future<void> grant(String providerId, String? scopeId) =>
      _enter((who, data) async {
        if (!who.owner)
          throw const GroupNotice('صاحب المنصة بس هو اللي يدي الصلاحية.');
        final grants = _map(data, 'grants');
        if (scopeId == null) {
          grants.remove(providerId);
        } else {
          grants[providerId] = scopeId;
        }
      }, write: true);
  Future<String> create(
          String name, String icon, CommunityScope scope, String scopeId) =>
      _enter((who, data) async {
        if ((scope == CommunityScope.platform && !who.owner) ||
            (scope != CommunityScope.platform &&
                !_hasScope(who, data, scope, scopeId)))
          throw const GroupNotice('مفيش صلاحية لإنشاء الجروب بالنطاق ده.');
        final id = 'group-${DateTime.now().microsecondsSinceEpoch}';
        _name(name, icon);
        _rows(data)[id] = {
          'name': name.trim(),
          'icon': icon,
          'scope': scope.name,
          'scopeId': scope == CommunityScope.platform ? '' : scopeId,
          'owner': who.memberId,
          'members': <String, dynamic>{}
        };
        return id;
      }, write: true);
  void _name(String name, String icon) {
    if (name.trim().isEmpty || name.trim().length > 60 || !icons.contains(icon))
      throw const GroupNotice('اكتب اسم لحد 60 حرف واختار أيقونة.');
  }

  Future<void> edit(String id, String name, String icon) =>
      _enter((who, data) async {
        final row = _row(data, id);
        if (!_manage(who, data, row))
          throw const GroupNotice('مفيش صلاحية للتعديل.');
        _name(name, icon);
        row['name'] = name.trim();
        row['icon'] = icon;
      }, write: true);
  Future<void> suspend(String id, bool suspend) => _enter((who, data) async {
        if (!who.owner) throw const GroupNotice('الإيقاف لصاحب المنصة بس.');
        _row(data, id)['suspended'] = suspend;
      }, write: true);
  Future<void> request(String id) => _enter((who, data) async {
        final row = _row(data, id);
        if (row['suspended'] == true ||
            !who.premium ||
            !await eligible(
                _scope(row), row['scopeId'] as String, who.memberId))
          throw const GroupNotice('الجروب مش متاح للحساب ده.');
        if (_status(row, who.memberId) != GroupDecision.none) return;
        _members(row)[who.memberId] = {'name': who.name, 'state': 'pending'};
      }, write: true);
  Future<List<GroupApplicant>> applicants(String id) =>
      _enter((who, data) async {
        final row = _row(data, id);
        if (!_manage(who, data, row))
          throw const GroupNotice('مفيش صلاحية لمراجعة الطلبات.');
        return _members(row)
            .entries
            .map((e) => GroupApplicant(
                e.key, (e.value as Map)['name'] as String, _status(row, e.key)))
            .toList();
      });
  Future<void> decide(String id, String memberId, bool approve) =>
      _enter((who, data) async {
        final row = _row(data, id);
        if (!_manage(who, data, row) ||
            row['suspended'] == true ||
            _status(row, memberId) != GroupDecision.pending)
          throw const GroupNotice('الطلب مش متاح للمراجعة.');
        if (approve &&
            !await eligible(_scope(row), row['scopeId'] as String, memberId))
          throw const GroupNotice('العضو مبقاش تابع للنطاق ده.');
        (_members(row)[memberId] as Map)['state'] =
            approve ? 'approved' : 'declined';
      }, write: true);
  Future<void> moderator(String id, String? memberId) =>
      _enter((who, data) async {
        final row = _row(data, id);
        if (!who.owner &&
            (row['owner'] != who.memberId || !_manage(who, data, row)))
          throw const GroupNotice('تعيين المشرف لصاحب الجروب.');
        if (memberId != null &&
            _status(row, memberId) != GroupDecision.approved)
          throw const GroupNotice('المشرف لازم يكون عضو مقبول.');
        row['moderator'] = memberId;
      }, write: true);
}
