// The member's three controls on his own subscription: end, renew, pause.
//
// The rule each one answers, in the order the card shows them:
//   - ending it is a small grey link, and only in the first day;
//   - renewing appears only in the last two days;
//   - pausing exists only when the gym offers it, and its own number is the
//     ceiling, with the days handed back on the end date.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/freeze_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/membership_card/membership_card_screen.dart';
import 'package:gym_reach/models/membership.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Membership _m({
  required DateTime startedAt,
  required DateTime endsAt,
  MembershipHold? hold,
}) =>
    Membership(
      id: 'MS-1',
      memberId: 'm-1',
      gymId: 'iron-house',
      planId: 'm',
      planName: 'شهري',
      status: MembershipStatus.active,
      startedAt: startedAt,
      endsAt: endsAt,
      visits: 3,
      paid: 2000,
      hold: hold,
    );

Future<void> _pumpCard(WidgetTester tester, MockApiClient api) async {
  tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: MembershipCardScreen(api: api, onOpenGym: (_) {}),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('ending is on the table only in the first day', () {
    final DateTime now = DateTime.now();
    expect(
        _m(startedAt: now.subtract(const Duration(hours: 2)), endsAt: now.add(
                const Duration(days: 28)))
            .canEndAt(now),
        isTrue);
    expect(
        _m(startedAt: now.subtract(const Duration(days: 25)), endsAt: now.add(
                const Duration(days: 5)))
            .canEndAt(now),
        isFalse,
        reason: 'after the first day, closing it is a talk with the gym');
    // A paused membership offers resuming, not ending.
    expect(
        _m(
          startedAt: now.subtract(const Duration(hours: 2)),
          endsAt: now.add(const Duration(days: 28)),
          hold: MembershipHold(
              frozenAt: now, remainingDays: 28, days: 7),
        ).canEndAt(now),
        isFalse);
  });

  test('renewing is on the table only in the last two days', () {
    final DateTime now = DateTime.now();
    bool renew(int daysLeft) =>
        _m(startedAt: now.subtract(Duration(days: 30 - daysLeft)),
                endsAt: now.add(Duration(days: daysLeft)))
            .canRenew;
    expect(renew(20), isFalse, reason: 'days he has already paid for');
    expect(renew(3), isFalse);
    expect(renew(2), isTrue);
    expect(renew(1), isTrue);
  });

  testWidgets('the demo card offers neither ending nor renewing', (tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pumpCard(tester, api);

    // The seeded membership started 25 days ago and has 20 days left, so
    // neither control belongs on it.
    expect(find.byKey(const Key('membership-end-link')), findsNothing);
    expect(find.text('إنهاء الاشتراك'), findsNothing);
    expect(find.byKey(const Key('membership-renew')), findsNothing);
    // The gym has saved no freeze offer, so there is no pause control either.
    expect(find.byKey(const Key('membership-pause')), findsNothing);
  });

  testWidgets('the gym that offers a pause gets one, up to its own number',
      (tester) async {
    await FreezeStore().write('iron-house', 7);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pumpCard(tester, api);

    final Finder pause = find.byKey(const Key('membership-pause'));
    expect(pause, findsOneWidget);
    expect(find.textContaining('7'), findsWidgets);

    await tester.tap(pause);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('freeze-days-field')), findsOneWidget);

    // More days than the gym allows is refused, and says whose number it is.
    await tester.enterText(find.byKey(const Key('freeze-days-field')), '9');
    await tester.tap(find.byKey(const Key('freeze-confirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('أقصى مدة عند الجيم 7 يوم'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('freeze-days-field')), '3');
    await tester.tap(find.byKey(const Key('freeze-confirm')));
    await tester.pumpAndSettle();

    final Membership after = (await api.membership('m-1'))!;
    expect(after.frozen, isTrue, reason: 'the pause is on the membership');
    expect(find.text('استكمل الاشتراك'), findsOneWidget);
  });

  testWidgets('inside the first day the card offers the grey link',
      (tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..membershipStartedAt = DateTime.now().subtract(const Duration(hours: 3));
    await _pumpCard(tester, api);

    expect(find.byKey(const Key('membership-end-link')), findsOneWidget);
    expect(find.text('إلغاء الاشتراك'), findsOneWidget);
    // It is the small link, never the danger button.
    expect(find.text('إنهاء الاشتراك'), findsNothing);
    expect(find.text('تنهي الاشتراك؟'), findsNothing);

    await tester.tap(find.byKey(const Key('membership-end-link')));
    await tester.pumpAndSettle();
    expect(find.text('تنهي الاشتراك؟'), findsOneWidget);
  });

  testWidgets('twenty-six hours in, the link is gone', (tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..membershipStartedAt = DateTime.now().subtract(const Duration(hours: 26));
    await _pumpCard(tester, api);

    expect(find.byKey(const Key('membership-end-link')), findsNothing);
    expect(find.text('إلغاء الاشتراك'), findsNothing);
  });

  testWidgets('the card carries no destructive button for ending it',
      (tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pumpCard(tester, api);
    // What he complained about: a big red button under the card. It is gone;
    // when ending is offered at all it is a small grey link in the first day,
    // and that rule is the model's (canEndAt) rather than the screen's.
    expect(find.text('إنهاء الاشتراك'), findsNothing);
    expect(find.text('إلغاء الاشتراك'), findsNothing);
  });
}
