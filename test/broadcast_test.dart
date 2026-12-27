// Item 18: a broadcast goes to one audience only. Gyms alone, members alone,
// coaches alone, and never one blast that reaches all three.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/app_notice.dart';
import 'package:gym_reach/models/broadcast.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<MockApiClient> ownerApi() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // Owner is a record on the device, not the address. The API asks the
    // record, so the record is what the test sets.
    await OwnerRecord().set('member@example.com');
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com');
    return api;
  }

  test('a gyms-only broadcast reaches gym inboxes and nothing else', () async {
    final MockApiClient api = await ownerApi();
    final Broadcast sent = await api.sendBroadcast(
      audience: BroadcastAudience.gyms,
      title: 'اجتماع الجيمات',
      body: 'الخميس الساعة 8.',
    );
    expect(sent.audience, BroadcastAudience.gyms);
    expect(sent.recipients, greaterThan(0));

    final List<AppNotice> iron =
        await api.notices(const NoticeScope(NoticeRole.gym, 'p-iron'));
    expect(iron.any((AppNotice n) => n.title == 'اجتماع الجيمات'), isTrue);

    // Not to members, and not to coaches.
    final List<AppNotice> member =
        await api.notices(NoticeScope(NoticeRole.member, 'GR-4821-77'));
    expect(member.any((AppNotice n) => n.title == 'اجتماع الجيمات'), isFalse);
    final List<AppNotice> coach =
        await api.notices(const NoticeScope(NoticeRole.coach, 'p-ahmed'));
    expect(coach.any((AppNotice n) => n.title == 'اجتماع الجيمات'), isFalse);
  });

  test('a members-only broadcast reaches the member and no gym', () async {
    final MockApiClient api = await ownerApi();
    // The member this device holds is the one a members broadcast reaches.
    final String memberId = (await api.currentMember()).id;
    await api.sendBroadcast(
      audience: BroadcastAudience.members,
      title: 'خصم الشهر',
      body: 'على كل الخطط.',
    );
    final List<AppNotice> member =
        await api.notices(NoticeScope(NoticeRole.member, memberId));
    expect(member.any((AppNotice n) => n.title == 'خصم الشهر'), isTrue);
    final List<AppNotice> iron =
        await api.notices(const NoticeScope(NoticeRole.gym, 'p-iron'));
    expect(iron.any((AppNotice n) => n.title == 'خصم الشهر'), isFalse);
  });

  test('a coaches-only broadcast reaches coaches and no member', () async {
    final MockApiClient api = await ownerApi();
    final Broadcast sent = await api.sendBroadcast(
      audience: BroadcastAudience.coaches,
      title: 'شهادة المدربين',
      body: 'ارفعوا الشهادات.',
    );
    expect(sent.recipients, greaterThan(0));
    final List<AppNotice> coach =
        await api.notices(const NoticeScope(NoticeRole.coach, 'p-ahmed'));
    expect(coach.any((AppNotice n) => n.title == 'شهادة المدربين'), isTrue);
    final List<AppNotice> member =
        await api.notices(NoticeScope(NoticeRole.member, 'GR-4821-77'));
    expect(member.any((AppNotice n) => n.title == 'شهادة المدربين'), isFalse);
  });

  test('only the owner broadcasts, and an empty message is refused', () async {
    final MockApiClient api = await ownerApi();
    await expectLater(
      api.sendBroadcast(
          audience: BroadcastAudience.members, title: '', body: ''),
      throwsA(isA<ArgumentError>()),
    );
    await api.setActiveAccount('iron.house@gymreach.test');
    await expectLater(
      api.sendBroadcast(
          audience: BroadcastAudience.gyms, title: 'x', body: 'y'),
      throwsA(isA<StateError>()),
    );
    expect(await api.broadcasts(), isEmpty);
  });
}
