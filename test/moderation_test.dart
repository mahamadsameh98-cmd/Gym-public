import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/moderation_store.dart';
import 'package:gym_reach/models/moderation.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  ModerationStore storeFor(String? Function() who, bool owner) =>
      ModerationStore(actor: () async => who(), isOwner: () async => owner);

  test('a report never blocks anyone and only the owner sees the queue',
      () async {
    String? me = 'member-a';
    final store = storeFor(() => me, false);
    await store.report(
        targetId: 'member-b',
        targetName: 'محمود',
        reason: 'إساءة',
        groupId: 'g1');
    expect(await store.isBlocked('member-b'), isFalse);
    await expectLater(store.queue(), throwsA(isA<ModerationNotice>()));

    final owner = storeFor(() => me, true);
    final queue = await owner.queue();
    expect(queue, hasLength(1));
    expect(queue.single.targetId, 'member-b');
    expect(queue.single.status, ReportStatus.open);
    await owner.review(queue.single.id, ReportStatus.dismissed);
    expect((await owner.queue()).single.status, ReportStatus.dismissed);
  });

  test('reporting yourself or with no reason is refused', () async {
    String? me = 'member-a';
    final store = storeFor(() => me, false);
    await expectLater(
        store.report(targetId: 'member-a', targetName: 'أنا', reason: 'x'),
        throwsA(isA<ModerationNotice>()));
    await expectLater(
        store.report(targetId: 'member-b', targetName: 'محمود', reason: '   '),
        throwsA(isA<ModerationNotice>()));
  });

  test('owner block needs a reason, keeps the account and can be reversed',
      () async {
    String? me = 'owner';
    final member = storeFor(() => me, false);
    await expectLater(
        member.blockAccount(
            accountId: 'gym-1', accountName: 'جيم', reason: 'تكرار مخالفة'),
        throwsA(isA<ModerationNotice>()));

    final owner = storeFor(() => me, true);
    await expectLater(
        owner.blockAccount(accountId: 'gym-1', accountName: 'جيم', reason: ' '),
        throwsA(isA<ModerationNotice>()));
    await owner.blockAccount(
        accountId: 'gym-1', accountName: 'جيم', reason: 'تكرار مخالفة');
    expect(await owner.isBlocked('gym-1'), isTrue);
    expect((await owner.blockedAccounts()).single.reason, 'تكرار مخالفة');
    await owner.unblockAccount('gym-1');
    expect(await owner.isBlocked('gym-1'), isFalse);
  });

  test(
      'a personal block hides both ways everywhere and lists only for the setter',
      () async {
    String? me = 'member-a';
    final a = storeFor(() => me, false);
    await a.blockPerson('member-b');

    expect(await a.hides('member-a', 'member-b'), isTrue);
    expect(await a.hides('member-b', 'member-a'), isTrue);
    expect(await a.hides('member-c', 'member-b'), isFalse);
    expect(await a.hides('member-a', 'member-c'), isFalse);
    expect(await a.isBlocked('member-b'), isFalse);
    expect((await a.myBlockedPeople()).single.other, 'member-b');

    me = 'member-b';
    final b = storeFor(() => me, false);
    expect(await b.myBlockedPeople(), isEmpty);
    expect(await b.hides('member-b', 'member-a'), isTrue);

    await b.unblockPerson('member-a');
    expect(await b.hides('member-b', 'member-a'), isTrue);

    me = 'member-a';
    await a.unblockPerson('member-b');
    expect(await a.hides('member-a', 'member-b'), isFalse);
  });

  test('reversing one block leaves an independent block the other set',
      () async {
    String? me = 'member-a';
    final a = storeFor(() => me, false);
    await a.blockPerson('member-b');

    me = 'member-b';
    final b = storeFor(() => me, false);
    await b.blockPerson('member-a');

    me = 'member-a';
    await a.unblockPerson('member-b');
    expect(await a.hides('member-a', 'member-b'), isTrue);
    expect(await a.myBlockedPeople(), isEmpty);
  });
}
