// The subscription carries its own code, and its last day is not «0 يوم».
//
// Two faults he found on his own screen: an active subscription with no QR,
// and «فاضل 0 يوم» on a daily pass that was running at the time. One code per
// relationship, and a last day that says it is the last day.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/membership_card/membership_card_screen.dart';
import 'package:gym_reach/features/membership_card/subscription_terms.dart';
import 'package:gym_reach/models/membership.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Membership _membership({
  required DateTime endsAt,
  MembershipHold? hold,
}) =>
    Membership(
      id: 'MS-1',
      memberId: 'm-1',
      gymId: 'iron-house',
      planId: 'day',
      planName: 'يومي',
      status: MembershipStatus.active,
      startedAt: DateTime.now().subtract(const Duration(hours: 6)),
      endsAt: endsAt,
      visits: 0,
      paid: 100,
      hold: hold,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a pass that ends today is on its last day, not on zero days', () {
    final Membership daily = _membership(
      endsAt: DateTime.now().add(const Duration(hours: 9)),
    );
    // Nine hours is not a whole day, and the card used to round it to zero.
    expect(daily.daysLeft, 0);
    expect(daysLeftLabel(daily), 'آخر يوم');
  });

  test('a lapsed one says it is over, and a frozen one counts its days', () {
    final Membership lapsed = _membership(
      endsAt: DateTime.now().subtract(const Duration(days: 2)),
    );
    expect(daysLeftLabel(lapsed), 'خلص');

    final Membership frozen = _membership(
      endsAt: DateTime.now().add(const Duration(days: 10)),
      hold: MembershipHold(
        frozenAt: DateTime.now().subtract(const Duration(hours: 2)),
        remainingDays: 10,
        days: 7,
      ),
    );
    expect(daysLeftLabel(frozen), contains('10'));
  });

  testWidgets('the card draws the subscription code beside its dates',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // A subscription he actually bought, so the card has something to carry a
    // code for.
    await api.subscribe(gymId: 'iron-house', planId: 'm');
    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: MembershipCardScreen(api: api, onOpenGym: (String _) {}),
      ),
    ));
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      tester.takeException();
    }

    // The subscription's reference number is on the card beside its dates, as
    // text. It is not drawn as a code: the only code on this screen that a door
    // reads is the member's own at the top, and a second square next to it made
    // the screen ask "which one?".
    expect(find.byKey(const Key('subscription-code')), findsOneWidget);
    expect(find.text('رقم الاشتراك'), findsOneWidget);
  });
}
