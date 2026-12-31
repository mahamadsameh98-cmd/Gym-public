// The community list when the database cannot be reached.
//
// A member standing in a gym basement with no signal still sees the groups he
// is in: the device keeps the last list it read, per account, and the screen
// says the list is old. Nothing is ever written from that copy, and one
// account's list is never shown to another.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/community/community_source.dart';
import 'package:gym_reach/models/community_group.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A database that answers, then stops answering.
class _FlakyDocs extends MemoryCommunityDocs {
  _FlakyDocs(this.fail);

  bool fail;

  @override
  Future<List<MapEntry<String, Map<String, dynamic>>>> discover() async {
    if (fail) {
      throw StateError('مفيش نت');
    }
    return super.discover();
  }

  @override
  Future<Map<String, Map<String, dynamic>>> members(String groupId) async {
    if (fail) {
      throw StateError('مفيش نت');
    }
    return super.members(groupId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  late GroupAuthority? who;
  late _FlakyDocs docs;
  late CommunityService service;

  setUp(() {
    who = const GroupAuthority(memberId: 'm-1', name: 'محمد');
    docs = _FlakyDocs(false);
    service = CommunityService(
      docs,
      () async => who,
      (CommunityScope scope, String scopeId, String memberId) async => true,
    );
  });

  Future<void> seed() async {
    await docs.writeGroup(
        'g1',
        groupToMap(
            name: 'حديد',
            icon: 'team',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'someone'));
    await docs.writeGroup(
        'g2',
        groupToMap(
            name: 'كارديو',
            icon: 'gym',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'someone'));
  }

  test('a list that was read is kept, and comes back when the read fails',
      () async {
    await seed();
    final CommunityList fresh = await service.listWithState(who!);
    expect(fresh.fromCache, isFalse);
    expect(fresh.groups.map((CommunityGroup g) => g.name), contains('حديد'));

    docs.fail = true;
    final CommunityList cached = await service.listWithState(who!);
    expect(cached.fromCache, isTrue);
    expect(cached.cachedAt, isNotNull);
    expect(cached.groups.map((CommunityGroup g) => g.name), contains('حديد'));
    expect(cached.groups.map((CommunityGroup g) => g.name), contains('كارديو'));
  });

  test('with nothing saved, a failed read is still a failure', () async {
    docs.fail = true;
    await expectLater(service.listWithState(who!), throwsA(isA<StateError>()));
  });

  test('a search narrows the copy and never replaces it', () async {
    await seed();
    await service.listWithState(who!);

    // A search that succeeds must not save the narrowed answer over the full
    // list: the next launch offline would then show one group and call it the
    // community.
    final CommunityList narrowed = await service.listWithState(who!, search: 'حديد');
    expect(narrowed.groups, hasLength(1));

    docs.fail = true;
    final CommunityList offline = await service.listWithState(who!);
    expect(offline.fromCache, isTrue);
    expect(offline.groups, hasLength(2));

    final CommunityList offlineSearch =
        await service.listWithState(who!, search: 'كارديو');
    expect(offlineSearch.fromCache, isTrue);
    expect(offlineSearch.groups.single.name, 'كارديو');
  });

  test('one account never sees the list saved by another', () async {
    await seed();
    await service.listWithState(who!);

    docs.fail = true;
    who = const GroupAuthority(memberId: 'm-2', name: 'حد تاني');
    await expectLater(service.listWithState(who!), throwsA(isA<StateError>()));
  });

  test('a group the member may manage keeps that fact in the copy', () async {
    who = const GroupAuthority(memberId: 'm-3', name: 'صاحب', owner: true);
    await seed();
    await service.listWithState(who!);

    docs.fail = true;
    final CommunityList cached = await service.listWithState(who!);
    expect(cached.fromCache, isTrue);
    expect(cached.groups.every((CommunityGroup g) => g.canManage), isTrue);
  });
}
