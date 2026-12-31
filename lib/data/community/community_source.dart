import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

import '../../models/community_group.dart';
import '../firebase/bounded_read.dart';

/// The community, on one shape.
///
/// A group is a document, a member is a document under it, and the same shape
/// is used whether the answer comes from the server or from this device. The
/// shape is the published rules' shape — `ownerUid`, `moderatorIds`, and a
/// `members/{uid}` document whose `state` is what a join request and an
/// approval both write — so a build on the device and a build on Firestore
/// cannot drift into two different products.
abstract class CommunityDocs {
  /// Every group that is not suspended. Discovery is open to any signed-in
  /// member: a group nobody can find is a group nobody can join.
  Future<List<MapEntry<String, Map<String, dynamic>>>> discover();

  Future<Map<String, dynamic>?> group(String id);

  /// The member documents of one group. Only the group's owner, its moderators
  /// and its members may read these.
  Future<Map<String, Map<String, dynamic>>> members(String groupId);

  Future<void> writeGroup(String id, Map<String, dynamic> data);

  Future<void> writeMember(
      String groupId, String uid, Map<String, dynamic> data);

  Future<void> bumpMemberCount(String groupId, int delta);

  /// The platform owner's grant of community creation, per provider.
  Future<Map<String, String>> grants();

  Future<void> writeGrant(String providerId, String? scopeId);
}

/// A group as the database holds it.
Map<String, dynamic> groupToMap({
  required String name,
  required String icon,
  required CommunityScope scope,
  required String scopeId,
  required String ownerUid,
  List<String> moderatorIds = const <String>[],
  int memberCount = 0,
  bool suspended = false,
}) =>
    <String, dynamic>{
      'name': name.trim(),
      'icon': icon,
      'scope': scope.name,
      'scopeId': scope == CommunityScope.platform ? '' : scopeId,
      'ownerUid': ownerUid,
      'moderatorIds': moderatorIds,
      'memberCount': memberCount,
      'suspended': suspended,
    };

/// A member document. [state] is the whole of a join request: a member writes
/// his own as `pending`, and only the group's owner or a moderator moves it to
/// `approved` or `declined`.
Map<String, dynamic> memberToMap({required String name, required String state}) =>
    <String, dynamic>{'name': name.trim(), 'state': state};

GroupDecision decisionOf(Object? state) {
  switch (state) {
    case 'pending':
      return GroupDecision.pending;
    case 'approved':
      return GroupDecision.approved;
    case 'declined':
      return GroupDecision.declined;
    default:
      return GroupDecision.none;
  }
}

/// The community's operations, over whichever document store it was given.
///
/// The checks here are the same checks the rules make, so the device and the
/// server answer the same way; on the server they are a courtesy, and the rules
/// are the gate.
/// The group list, and whether it is the device's last copy of it.
///
/// A member standing in a gym basement still deserves to see the groups he is
/// in; what he must not get is a stale list that pretends to be today's, or a
/// cached list used to write anything. Reads fall back to the copy, writes
/// never do, and the screen says when it is showing the copy.
class CommunityList {
  const CommunityList(
    this.groups, {
    this.fromCache = false,
    this.cachedAt,
  });

  final List<CommunityGroup> groups;
  final bool fromCache;
  final DateTime? cachedAt;
}

/// The last group list this account saw, on this device.
///
/// Keyed by the member's own id, so one account's groups are never shown to
/// another on the same phone. Nothing private is kept: a group's name, icon,
/// scope and count, and whether he may manage it — the same facts the list
/// draws. Messages and the member list are never cached.
class CommunityGroupCache {
  CommunityGroupCache([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static String keyFor(String memberId) => 'community.groups.v1:$memberId';

  Future<SharedPreferences?> _store() async {
    try {
      return _prefs ?? await SharedPreferences.getInstance();
    } on Object {
      return null;
    }
  }

  Future<void> write(String memberId, List<CommunityGroup> rows,
      {DateTime? now}) async {
    final SharedPreferences? prefs = await _store();
    if (prefs == null) {
      return;
    }
    final Map<String, dynamic> doc = <String, dynamic>{
      'at': (now ?? DateTime.now()).toIso8601String(),
      'rows': <Map<String, dynamic>>[
        for (final CommunityGroup g in rows)
          <String, dynamic>{
            'id': g.id,
            'name': g.name,
            'icon': g.icon,
            'scope': g.scope.name,
            'scopeId': g.scopeId,
            'ownerId': g.ownerId,
            'canManage': g.canManage,
            'suspended': g.suspended,
            'join': g.join.name,
            'memberCount': g.memberCount,
          },
      ],
    };
    await prefs.setString(keyFor(memberId), jsonEncode(doc));
  }

  Future<CommunityList?> read(String memberId) async {
    final SharedPreferences? prefs = await _store();
    final String? raw = prefs?.getString(keyFor(memberId));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final List<dynamic> rows = decoded['rows'] as List<dynamic>? ?? <dynamic>[];
      return CommunityList(
        <CommunityGroup>[
          for (final dynamic row in rows)
            if (row is Map<String, dynamic>)
              CommunityGroup(
                id: row['id'] as String? ?? '',
                name: row['name'] as String? ?? '',
                icon: row['icon'] as String? ?? '',
                scope: CommunityScope.values.firstWhere(
                  (CommunityScope v) => v.name == row['scope'],
                  orElse: () => CommunityScope.platform,
                ),
                scopeId: row['scopeId'] as String? ?? '',
                ownerId: row['ownerId'] as String? ?? '',
                canManage: row['canManage'] == true,
                suspended: row['suspended'] == true,
                join: GroupDecision.values.firstWhere(
                  (GroupDecision v) => v.name == row['join'],
                  orElse: () => GroupDecision.none,
                ),
                memberCount: (row['memberCount'] as num?)?.toInt() ?? 0,
              ),
        ],
        fromCache: true,
        cachedAt: DateTime.tryParse(decoded['at'] as String? ?? ''),
      );
    } on Object {
      // A cache that cannot be read is a cache that is not there.
      return null;
    }
  }
}

class CommunityService {
  CommunityService(this.docs, this.actor, this.eligible, {CommunityGroupCache? cache})
      : _cache = cache ?? CommunityGroupCache();

  final CommunityDocs docs;
  final CommunityGroupCache _cache;
  final Future<GroupAuthority?> Function() actor;
  final Future<bool> Function(CommunityScope scope, String scopeId, String memberId)
      eligible;

  static const icons = <String>{'training', 'team', 'gym', 'chat'};

  Future<T> _as<T>(Future<T> Function(GroupAuthority who) run) async {
    final GroupAuthority? who = await actor();
    if (who == null) {
      throw const GroupNotice('سجّل دخول الأول.');
    }
    final T result = await run(who);
    final GroupAuthority? after = await actor();
    if (after?.memberId != who.memberId) {
      throw const GroupNotice('الحساب اتغيّر. افتح الصفحة تاني.');
    }
    return result;
  }

  CommunityScope _scopeOf(Map<String, dynamic> row) =>
      CommunityScope.values.byName(row['scope'] as String? ?? 'platform');

  List<String> _moderators(Map<String, dynamic> row) =>
      <String>[...(row['moderatorIds'] as List<Object?>? ?? const <Object?>[])
          .whereType<String>()];

  bool _isOwner(Map<String, dynamic> row, String uid) =>
      row['ownerUid'] == uid;

  bool _isModerator(Map<String, dynamic> row, String uid) =>
      _moderators(row).contains(uid);

  /// Who may change this group.
  ///
  /// The platform owner, the group's owner while he still holds the grant that
  /// let him make it, and a moderator who is himself an approved member. A
  /// suspended group is nobody's to edit but the platform's.
  Future<bool> _manage(
      GroupAuthority who, Map<String, dynamic> row, Map<String, dynamic>? me) async {
    if (who.owner) {
      return true;
    }
    if (row['suspended'] == true) {
      return false;
    }
    if (_isOwner(row, who.memberId)) {
      if (_scopeOf(row) == CommunityScope.platform) {
        return true;
      }
      // A provider's group lives on the grant that made it: revoked, it stops
      // being his to edit.
      return (await creationScope(who)) == (row['scopeId'] as String? ?? '');
    }
    return _isModerator(row, who.memberId) &&
        decisionOf(me?['state']) == GroupDecision.approved;
  }

  /// The groups, from the database, or from this device when the database
  /// cannot be reached.
  ///
  /// A failed read is not an empty community: the member gets the list he saw
  /// last, marked with when it was, and the screen says so. A search narrows
  /// whatever came back; it never replaces the saved full list with a
  /// narrowed one.
  Future<CommunityList> listWithState(GroupAuthority who,
      {String search = ''}) async {
    final String needle = search.trim().toLowerCase();
    try {
      final List<CommunityGroup> rows = await list(who, search: search);
      if (needle.isEmpty) {
        await _cache.write(who.memberId, rows);
      }
      return CommunityList(rows);
    } on Object {
      final CommunityList? cached = await _cache.read(who.memberId);
      if (cached == null) {
        rethrow;
      }
      return CommunityList(
        needle.isEmpty
            ? cached.groups
            : <CommunityGroup>[
                for (final CommunityGroup g in cached.groups)
                  if (g.name.toLowerCase().contains(needle)) g,
              ],
        fromCache: true,
        cachedAt: cached.cachedAt,
      );
    }
  }

  Future<List<CommunityGroup>> list(GroupAuthority who, {String search = ''}) async {
    final String needle = search.trim().toLowerCase();
    final List<CommunityGroup> found = <CommunityGroup>[];
    for (final MapEntry<String, Map<String, dynamic>> e in await docs.discover()) {
      final Map<String, dynamic> row = e.value;
      if (needle.isNotEmpty &&
          !(row['name'] as String? ?? '').toLowerCase().contains(needle)) {
        continue;
      }
      final Map<String, dynamic>? mine = who.owner
          ? null
          : (await docs.members(e.key))[who.memberId];
      final bool manages = await _manage(who, row, mine);
      final bool inScope = await eligible(
          _scopeOf(row), row['scopeId'] as String? ?? '', who.memberId);
      if (manages || inScope) {
        found.add(CommunityGroup(
          id: e.key,
          name: row['name'] as String? ?? '',
          icon: row['icon'] as String? ?? '',
          scope: _scopeOf(row),
          scopeId: row['scopeId'] as String? ?? '',
          ownerId: row['ownerUid'] as String? ?? '',
          canManage: manages,
          suspended: row['suspended'] == true,
          join: decisionOf(mine?['state']),
          memberCount: (row['memberCount'] as num?)?.round() ?? 0,
        ));
      }
    }
    return found;
  }

  Future<String?> creationScope(GroupAuthority who) async {
    if (who.owner) {
      return '';
    }
    final String? granted = (await docs.grants())[who.providerId];
    return granted != null && who.allowedScopeIds.contains(granted)
        ? granted
        : null;
  }

  Future<bool> canCreate(GroupAuthority who) async {
    if (who.owner) {
      return true;
    }
    final String? granted = (await docs.grants())[who.providerId];
    return granted != null && who.allowedScopeIds.contains(granted);
  }

  Future<void> grant(GroupAuthority who, String providerId, String? scopeId) async {
    if (!who.owner) {
      throw const GroupNotice('صاحب المنصة بس هو اللي يدي الصلاحية.');
    }
    await docs.writeGrant(providerId, scopeId);
  }

  Future<String> create(GroupAuthority who, String name, String icon,
      CommunityScope scope, String scopeId) async {
    if ((scope == CommunityScope.platform && !who.owner) ||
        (scope != CommunityScope.platform &&
            !(await canCreate(who) &&
                (await creationScope(who)) == scopeId))) {
      throw const GroupNotice('مفيش صلاحية لإنشاء الجروب بالنطاق ده.');
    }
    _checkName(name, icon);
    final String id = 'group-${DateTime.now().microsecondsSinceEpoch}';
    await docs.writeGroup(
        id,
        groupToMap(
          name: name,
          icon: icon,
          scope: scope,
          scopeId: scopeId,
          ownerUid: who.memberId,
        ));
    return id;
  }

  void _checkName(String name, String icon) {
    if (name.trim().isEmpty || name.trim().length > 60 || !icons.contains(icon)) {
      throw const GroupNotice('اكتب اسم لحد 60 حرف واختار أيقونة.');
    }
  }

  Future<void> edit(
      GroupAuthority who, String id, String name, String icon) async {
    final Map<String, dynamic>? row = await docs.group(id);
    if (row == null) {
      throw const GroupNotice('الجروب مش موجود.');
    }
    if (!await _manage(who, row, (await docs.members(id))[who.memberId])) {
      throw const GroupNotice('مفيش صلاحية للتعديل.');
    }
    _checkName(name, icon);
    await docs.writeGroup(id, <String, dynamic>{'name': name.trim(), 'icon': icon});
  }

  Future<void> suspend(GroupAuthority who, String id, bool suspend) async {
    if (!who.owner) {
      throw const GroupNotice('الإيقاف لصاحب المنصة بس.');
    }
    await docs.writeGroup(id, <String, dynamic>{'suspended': suspend});
  }

  Future<void> request(GroupAuthority who, String id) async {
    final Map<String, dynamic>? row = await docs.group(id);
    if (row == null) {
      throw const GroupNotice('الجروب مش موجود.');
    }
    if (row['suspended'] == true ||
        !await eligible(_scopeOf(row), row['scopeId'] as String? ?? '', who.memberId)) {
      throw const GroupNotice('الجروب مش متاح للحساب ده.');
    }
    final Map<String, Map<String, dynamic>> current = await docs.members(id);
    if (decisionOf(current[who.memberId]?['state']) != GroupDecision.none) {
      return;
    }
    await docs.writeMember(
        id, who.memberId, memberToMap(name: who.name, state: 'pending'));
  }

  Future<List<GroupApplicant>> applicants(GroupAuthority who, String id) async {
    final Map<String, dynamic>? row = await docs.group(id);
    if (row == null) {
      throw const GroupNotice('الجروب مش موجود.');
    }
    final Map<String, Map<String, dynamic>> rows = await docs.members(id);
    if (!await _manage(who, row, rows[who.memberId])) {
      throw const GroupNotice('مفيش صلاحية لمراجعة الطلبات.');
    }
    return <GroupApplicant>[
      for (final MapEntry<String, Map<String, dynamic>> e in rows.entries)
        GroupApplicant(e.key, e.value['name'] as String? ?? '',
            decisionOf(e.value['state'])),
    ];
  }

  Future<void> decide(
      GroupAuthority who, String id, String memberId, bool approve) async {
    final Map<String, dynamic>? row = await docs.group(id);
    if (row == null) {
      throw const GroupNotice('الجروب مش موجود.');
    }
    final Map<String, Map<String, dynamic>> rows = await docs.members(id);
    if (!await _manage(who, row, rows[who.memberId]) ||
        row['suspended'] == true ||
        decisionOf(rows[memberId]?['state']) != GroupDecision.pending) {
      throw const GroupNotice('الطلب مش متاح للمراجعة.');
    }
    if (approve &&
        !await eligible(
            _scopeOf(row), row['scopeId'] as String? ?? '', memberId)) {
      throw const GroupNotice('العضو مبقاش تابع للنطاق ده.');
    }
    await docs.writeMember(id, memberId,
        memberToMap(name: rows[memberId]?['name'] as String? ?? '', state: approve ? 'approved' : 'declined'));
    await docs.bumpMemberCount(id, approve ? 1 : 0);
  }

  Future<void> moderator(GroupAuthority who, String id, String? memberId) async {
    final Map<String, dynamic>? row = await docs.group(id);
    if (row == null) {
      throw const GroupNotice('الجروب مش موجود.');
    }
    if (!who.owner && !_isOwner(row, who.memberId)) {
      throw const GroupNotice('تعيين المشرف لصاحب الجروب.');
    }
    if (memberId != null) {
      final Map<String, Map<String, dynamic>> rows = await docs.members(id);
      if (decisionOf(rows[memberId]?['state']) != GroupDecision.approved) {
        throw const GroupNotice('المشرف لازم يكون عضو مقبول.');
      }
    }
    final List<String> moderators = _moderators(row)
      ..removeWhere((String uid) => uid != memberId);
    if (memberId != null) {
      moderators.add(memberId);
    }
    await docs.writeGroup(id, <String, dynamic>{'moderatorIds': moderators});
  }
}

/// The device: the same shape, kept as JSON, so the demo build exercises the
/// same fields the server does.
class MemoryCommunityDocs implements CommunityDocs {
  MemoryCommunityDocs();

  static const String _key = 'gymreach.community.v2';
  static Future<void> _tail = Future<void>.value();

  Future<T> _with<T>(Future<T> Function(Map<String, dynamic>) run,
      {bool write = false}) {
    final Future<T> next = _tail.then((_) async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> data =
          jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
      final T result = await run(data);
      if (write) {
        await prefs.setString(_key, jsonEncode(data));
      }
      return result;
    });
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Map<String, dynamic> _groups(Map<String, dynamic> data) =>
      (data['groups'] ??= <String, dynamic>{}) as Map<String, dynamic>;
  Map<String, dynamic> _membersOf(Map<String, dynamic> data, String id) =>
      ((_groups(data)[id] as Map<String, dynamic>)['members'] ??=
          <String, dynamic>{}) as Map<String, dynamic>;

  @override
  Future<List<MapEntry<String, Map<String, dynamic>>>> discover() => _with(
      (Map<String, dynamic> data) async => <MapEntry<String, Map<String, dynamic>>>[
            for (final MapEntry<String, dynamic> e in _groups(data).entries)
              if ((e.value as Map<String, dynamic>)['suspended'] != true)
                MapEntry<String, Map<String, dynamic>>(
                    e.key, Map<String, dynamic>.from(e.value as Map)),
          ]);

  @override
  Future<Map<String, dynamic>?> group(String id) => _with(
      (Map<String, dynamic> data) async => _groups(data)[id] == null
          ? null
          : Map<String, dynamic>.from(_groups(data)[id] as Map));

  @override
  Future<Map<String, Map<String, dynamic>>> members(String groupId) =>
      _with((Map<String, dynamic> data) async => <String, Map<String, dynamic>>{
            for (final MapEntry<String, dynamic> e
                in _membersOf(data, groupId).entries)
              e.key: Map<String, dynamic>.from(e.value as Map),
          });

  @override
  Future<void> writeGroup(String id, Map<String, dynamic> data) =>
      _with((Map<String, dynamic> store) async {
        final Map<String, dynamic> existing =
            (_groups(store)[id] as Map<String, dynamic>?) ??
                <String, dynamic>{'members': <String, dynamic>{}};
        existing.addAll(data);
        existing['members'] ??= <String, dynamic>{};
        _groups(store)[id] = existing;
      }, write: true);

  @override
  Future<void> writeMember(
          String groupId, String uid, Map<String, dynamic> data) =>
      _with((Map<String, dynamic> store) async {
        _membersOf(store, groupId)[uid] = Map<String, dynamic>.from(data);
      }, write: true);

  @override
  Future<void> bumpMemberCount(String groupId, int delta) =>
      _with((Map<String, dynamic> store) async {
        if (delta == 0) {
          return;
        }
        final Map<String, dynamic>? row =
            _groups(store)[groupId] as Map<String, dynamic>?;
        if (row == null) {
          return;
        }
        final int count = (row['memberCount'] as num?)?.round() ?? 0;
        row['memberCount'] = count + delta;
      }, write: true);

  @override
  Future<Map<String, String>> grants() => _with(
      (Map<String, dynamic> data) async => <String, String>{
            for (final MapEntry<String, dynamic> e
                in ((data['grants'] ??= <String, dynamic>{})
                        as Map<String, dynamic>)
                    .entries)
              e.key: e.value as String,
          });

  @override
  Future<void> writeGrant(String providerId, String? scopeId) =>
      _with((Map<String, dynamic> store) async {
        final Map<String, dynamic> grants =
            (store['grants'] ??= <String, dynamic>{}) as Map<String, dynamic>;
        if (scopeId == null) {
          grants.remove(providerId);
        } else {
          grants[providerId] = scopeId;
        }
      }, write: true);
}

/// The server: `community/{groupId}` and `community/{groupId}/members/{uid}`.
class FirestoreCommunityDocs implements CommunityDocs {
  FirestoreCommunityDocs({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  /// Null when there is no project, which is what a build with no database
  /// hands the client.
  static CommunityDocs? tryForApp() {
    if (Firebase.apps.isEmpty) {
      return null;
    }
    return FirestoreCommunityDocs();
  }

  final FirebaseFirestore _db;

  static const String collection = 'community';

  CollectionReference<Map<String, dynamic>> get _groups =>
      _db.collection(collection);

  @override
  Future<List<MapEntry<String, Map<String, dynamic>>>> discover() async {
    // Filtered by `suspended`, which is the field the read rule checks: a query
    // for every group would be refused rather than filtered.
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _groups.where('suspended', isEqualTo: false).get().bounded();
    return <MapEntry<String, Map<String, dynamic>>>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
        MapEntry<String, Map<String, dynamic>>(doc.id, doc.data()),
    ];
  }

  @override
  Future<Map<String, dynamic>?> group(String id) async {
    final DocumentSnapshot<Map<String, dynamic>> doc = await _groups.doc(id).get().bounded();
    return doc.data();
  }

  @override
  Future<Map<String, Map<String, dynamic>>> members(String groupId) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _groups.doc(groupId).collection('members').get().bounded();
    return <String, Map<String, dynamic>>{
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
        doc.id: doc.data(),
    };
  }

  @override
  Future<void> writeGroup(String id, Map<String, dynamic> data) =>
      _groups.doc(id).set(data, SetOptions(merge: true));

  @override
  Future<void> writeMember(
          String groupId, String uid, Map<String, dynamic> data) =>
      _groups.doc(groupId).collection('members').doc(uid).set(data);

  @override
  Future<void> bumpMemberCount(String groupId, int delta) async {
    if (delta == 0) {
      return;
    }
    await _groups.doc(groupId).update(<String, dynamic>{
      'memberCount': FieldValue.increment(delta),
    });
  }

  @override
  Future<Map<String, String>> grants() async {
    // The platform owner's grant is a device decision today: it is not part of
    // the community documents and no rule publishes it.
    return <String, String>{};
  }

  @override
  Future<void> writeGrant(String providerId, String? scopeId) async {
    throw const GroupNotice(
        'صلاحية إنشاء الجروبات بتتظبط من حساب المنصة، مش من هنا.');
  }
}
