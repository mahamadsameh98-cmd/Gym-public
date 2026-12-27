// Item 18: a gym asks to turn its gold stars into Premium days, the owner sees
// the gym and the star count, writes the days and approves. The gym never sets
// the days.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/app_notice.dart';
import 'package:gym_reach/models/redemption_request.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the gym asks, the owner hears, writes the days and approves', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    final RedemptionRequest asked =
        await api.requestPremiumRedemption(gymId: 'iron-house', stars: 120);
    expect(asked.status, RedemptionStatus.pending);
    expect(asked.premiumDays, 0, reason: 'the gym cannot set the days');
    expect(asked.stars, 120);

    // The owner's inbox carries the ask with the gym and the count.
    final List<AppNotice> inbox = await api.notices(
        const NoticeScope(NoticeRole.admin, 'platform'));
    expect(inbox.single.title, contains('أيرون هاوس'));
    expect(inbox.single.body, contains('120'));

    // A gym account cannot approve its own request.
    await api.setActiveAccount('iron.house@gymreach.test');
    await expectLater(
      api.approveRedemption(requestId: asked.id, premiumDays: 30),
      throwsA(isA<StateError>()),
    );

    await OwnerRecord().set('member@example.com');

    await api.setActiveAccount('member@example.com');
    final RedemptionRequest approved =
        await api.approveRedemption(requestId: asked.id, premiumDays: 30);
    expect(approved.status, RedemptionStatus.approved);
    expect(approved.premiumDays, 30);

    // The gym is told what it got.
    final List<AppNotice> gymInbox =
        await api.notices(const NoticeScope(NoticeRole.gym, 'iron-house'));
    final AppNotice latest = gymInbox
        .firstWhere((AppNotice n) => n.id.startsWith('redemption-ok:'));
    expect(latest.body, contains('30 يوم'));
    expect((await api.redemptionRequests()).single.status,
        RedemptionStatus.approved);
  });

  test('a request with no stars, or days of zero, is refused', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await expectLater(
      api.requestPremiumRedemption(gymId: 'iron-house', stars: 0),
      throwsA(isA<ArgumentError>()),
    );
    final RedemptionRequest asked =
        await api.requestPremiumRedemption(gymId: 'iron-house', stars: 10);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await expectLater(
      api.approveRedemption(requestId: asked.id, premiumDays: 0),
      throwsA(isA<ArgumentError>()),
    );
  });
}
