// The community, over one document shape.
//
// Discovery is open to any signed-in member; a join request is written on the
// member's own document as `pending`; the group's owner or a moderator decides.
// These tests drive the service over the device store, which uses the same
// fields the server does, so the answers are the answers the rules will give.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/community/community_source.dart';
import 'package:gym_reach/models/community_group.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One signed-in account, swapped between tests.
class _Who {
  GroupAuthority? current;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  late _Who who;
  late MemoryCommunityDocs docs;
  late CommunityService service;
  bool eligible = true;

  setUp(() {
    eligible = true;
    who = _Who();
    docs = MemoryCommunityDocs();
    service = CommunityService(
      docs,
      () async => who.current,
      (CommunityScope scope, String scopeId, String memberId) async => eligible,
    );
  });

  GroupAuthority member(String id, {String name = 'عضو', bool owner = false}) =>
      GroupAuthority(memberId: id, name: name, owner: owner);

  test('a signed-in member sees the groups that are not suspended', () async {
    who.current = member('owner-1');
    await docs.writeGroup(
        'g1',
        groupToMap(
            name: 'حديد',
            icon: 'team',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'owner-1'));
    await docs.writeGroup(
        'g2',
        groupToMap(
            name: 'موقوف',
            icon: 'team',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'owner-1',
            suspended: true));

    who.current = member('m1');
    final List<CommunityGroup> seen = await service.list(who.current!);

    expect(seen.map((CommunityGroup g) => g.id), <String>['g1']);
    expect(seen.single.join, GroupDecision.none);
  });

  test('a request is written on the member own document, as pending', () async {
    who.current = member('owner-1');
    await docs.writeGroup(
        'g1',
        groupToMap(
            name: 'حديد',
            icon: 'team',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'owner-1'));

    who.current = member('m1', name: 'سامي');
    await service.request(who.current!, 'g1');

    final Map<String, dynamic> me = (await docs.members('g1'))['m1']!;
    expect(me['state'], 'pending');
    expect(me['name'], 'سامي');
    // The group's own document is not rewritten by a request.
    expect((await docs.group('g1'))!['memberCount'], 0);
  });

  test('the moderator approves and declines, and the count follows',
      () async {
    who.current = member('owner-1');
    await docs.writeGroup(
        'g1',
        groupToMap(
            name: 'حديد',
            icon: 'team',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'owner-1'));

    who.current = member('m1');
    await service.request(who.current!, 'g1');
    who.current = member('m2');
    await service.request(who.current!, 'g1');

    who.current = member('owner-1');
    final List<GroupApplicant> waiting = await service.applicants(who.current!, 'g1');
    expect(waiting.map((GroupApplicant a) => a.id).toSet(), <String>{'m1', 'm2'});
    expect(waiting.every((GroupApplicant a) => a.state == GroupDecision.pending),
        isTrue);

    await service.decide(who.current!, 'g1', 'm1', true);
    await service.decide(who.current!, 'g1', 'm2', false);

    final Map<String, Map<String, dynamic>> rows = await docs.members('g1');
    expect(rows['m1']!['state'], 'approved');
    expect(rows['m2']!['state'], 'declined');
    expect((await docs.group('g1'))!['memberCount'], 1);
  });

  test('a member outside the scope cannot request', () async {
    who.current = member('owner-1');
    await docs.writeGroup(
        'gym-group',
        groupToMap(
            name: 'جروب الجيم',
            icon: 'gym',
            scope: CommunityScope.gym,
            scopeId: 'iron-house',
            ownerUid: 'owner-1'));

    eligible = false;
    who.current = member('m1');
    await expectLater(
        service.request(who.current!, 'gym-group'),
        throwsA(isA<GroupNotice>()));
    expect(await docs.members('gym-group'), isEmpty);
  });

  test('a suspended group cannot be joined', () async {
    who.current = member('owner-1');
    await docs.writeGroup(
        'g1',
        groupToMap(
            name: 'موقوف',
            icon: 'team',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'owner-1',
            suspended: true));

    who.current = member('m1');
    await expectLater(
        service.request(who.current!, 'g1'), throwsA(isA<GroupNotice>()));
  });

  test('someone who does not own or moderate cannot decide or edit', () async {
    who.current = member('owner-1');
    await docs.writeGroup(
        'g1',
        groupToMap(
            name: 'حديد',
            icon: 'team',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'owner-1'));
    who.current = member('m1');
    await service.request(who.current!, 'g1');

    await expectLater(
        service.decide(who.current!, 'g1', 'm1', true),
        throwsA(isA<GroupNotice>()));
    await expectLater(
        service.edit(who.current!, 'g1', 'اسم تاني', 'team'),
        throwsA(isA<GroupNotice>()));
    await expectLater(service.applicants(who.current!, 'g1'),
        throwsA(isA<GroupNotice>()));
    // Nothing moved.
    expect((await docs.members('g1'))['m1']!['state'], 'pending');
    expect((await docs.group('g1'))!['name'], 'حديد');
  });

  test('a moderator who is an approved member can decide', () async {
    who.current = member('owner-1');
    await docs.writeGroup(
        'g1',
        groupToMap(
            name: 'حديد',
            icon: 'team',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'owner-1'));

    who.current = member('mod-1');
    await service.request(who.current!, 'g1');
    who.current = member('owner-1');
    await service.decide(who.current!, 'g1', 'mod-1', true);
    await service.moderator(who.current!, 'g1', 'mod-1');

    who.current = member('m2');
    await service.request(who.current!, 'g1');

    who.current = member('mod-1');
    await service.decide(who.current!, 'g1', 'm2', true);

    expect((await docs.members('g1'))['m2']!['state'], 'approved');
  });

  test('a second request never reopens a membership already decided',
      () async {
    who.current = member('owner-1');
    await docs.writeGroup(
        'g1',
        groupToMap(
            name: 'حديد',
            icon: 'team',
            scope: CommunityScope.platform,
            scopeId: '',
            ownerUid: 'owner-1'));

    who.current = member('m1');
    await service.request(who.current!, 'g1');
    who.current = member('owner-1');
    await service.decide(who.current!, 'g1', 'm1', true);

    // He asks again; the answer is already his, and asking changes nothing.
    who.current = member('m1');
    await service.request(who.current!, 'g1');

    expect((await docs.members('g1'))['m1']!['state'], 'approved');
    expect((await docs.group('g1'))!['memberCount'], 1);
  });
}
