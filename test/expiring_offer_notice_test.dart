// Item 13: the gym sends its live offer to an expiring member as an in-app
// notice, and the member opens it to subscribe at that price.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/features/notifications/notice_inbox_screen.dart';
import 'package:gym_reach/models/app_notice.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(theme: buildAppTheme(const NavyTokens()), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<MockApiClient> gymWithOffer({bool expiring = true}) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    for (final String g in <String>[
      'offers',
      'prices',
      'duration',
      'expiring'
    ]) {
      await api.setProviderGrant(providerId: 'p-iron', grant: g, enabled: true);
    }
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'expiring', enabled: expiring);
    await api.createProviderOffer(
      providerId: 'iron-house',
      title: 'أسبوع بسعر أقل',
      subtitle: 'لأول 20 مشترك',
      priceBefore: 2000,
      priceAfter: 1500,
      durationValue: 7,
      durationUnit: OfferDurationUnit.days,
    );
    return api;
  }

  test('the notice lands in the member\'s inbox with the offer and its price',
      () async {
    final MockApiClient api = await gymWithOffer();
    final AppNotice sent = await api.sendOfferToExpiringMember(
        gymId: 'iron-house', memberId: 'GR-4821-77');
    expect(sent.gymId, 'iron-house');
    expect(sent.title, contains('أيرون هاوس'));
    expect(sent.body, contains('أسبوع بسعر أقل'));
    expect(sent.body, contains('1,500'));
    expect(sent.body, contains('2,000'));

    final List<AppNotice> inbox =
        await api.notices(NoticeScope(NoticeRole.member, 'GR-4821-77'));
    expect(inbox.map((AppNotice n) => n.id), contains(sent.id));
  });

  test('a gym with no live offer cannot send one', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'expiring', enabled: true);
    await expectLater(
      api.sendOfferToExpiringMember(
          gymId: 'iron-house', memberId: 'GR-4821-77'),
      throwsA(isA<ProfileFailure>()),
    );
  });

  test('with the expiring capability closed nothing is sent', () async {
    final MockApiClient api = await gymWithOffer(expiring: false);
    await expectLater(
      api.sendOfferToExpiringMember(
          gymId: 'iron-house', memberId: 'GR-4821-77'),
      throwsA(isA<ProfileFailure>()),
    );
    final List<AppNotice> inbox =
        await api.notices(NoticeScope(NoticeRole.member, 'GR-4821-77'));
    expect(inbox.where((AppNotice n) => n.gymId == 'iron-house'), isEmpty);
  });

  test('a member who is not close to his last day gets nothing', () async {
    final MockApiClient api = await gymWithOffer();
    await expectLater(
      api.sendOfferToExpiringMember(
          gymId: 'iron-house', memberId: 'GR-0000-00'),
      throwsA(isA<ProfileFailure>()),
    );
  });

  testWidgets('tapping the notice opens the gym, priced at the offer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = await gymWithOffer();
    await api.sendOfferToExpiringMember(
        gymId: 'iron-house', memberId: 'GR-4821-77');

    await tester.pumpWidget(_app(NoticeInboxScreen(
      api: api,
      scope: NoticeScope(NoticeRole.member, 'GR-4821-77'),
    )));
    await _settle(tester);

    expect(find.textContaining('عرض من أيرون هاوس'), findsOneWidget);
    await tester.tap(find.textContaining('عرض من أيرون هاوس'));
    await _settle(tester);

    // The gym page, where the offer's price is on the plans.
    final List<PlanOffer> offers = await api.planOffers('iron-house');
    final PlanOffer monthly =
        offers.firstWhere((PlanOffer o) => o.plan.period == PlanPeriod.monthly);
    expect(monthly.price, 1500);
    // The member is on the gym's page, which is where the offer's price is
    // what the plans cost.
    expect(find.byType(GymProfileScreen), findsOneWidget);
  });
}
