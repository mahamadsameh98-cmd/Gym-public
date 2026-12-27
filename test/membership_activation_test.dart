import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/member.dart';
import 'package:gym_reach/models/membership.dart';
import 'package:gym_reach/features/booking/booking_flow_screen.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/features/confirmation/confirmation_screen.dart';
import 'package:gym_reach/features/payment/payment_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/surface_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('plan then branch goes straight to review, no start date',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // A fresh account with no membership of its own.
    await api.setActiveAccount('fresh@example.com', name: 'عضو جديد');
    await api.setHomeGym(
        memberId: (await api.currentMember()).id, gymId: 'iron-house');
    expect(await api.membership((await api.currentMember()).id), isNull);
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: BookingFlowScreen(api: api, gymId: 'iron-house'),
      ),
    ));
    await tester.pumpAndSettle();
    Finder card() => find
        .byWidgetPredicate((Widget w) => w is SurfaceCard && w.onTap != null)
        .first;

    expect(find.text('التاريخ'), findsNothing);
    await tester.tap(card());
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالي').last);
    await tester.pumpAndSettle();
    expect(find.text('اختار الفرع'), findsOneWidget);
    await tester.tap(card());
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالي').last);
    await tester.pumpAndSettle();

    expect(find.text('يوم البداية'), findsNothing);
    expect(find.text('راجع الاشتراك'), findsOneWidget);
    expect(find.text('فرع الزمالك'), findsWidgets);

    // The final action builds the draft and opens payment. No money moves: this
    // stops at the payment screen's first frame.
    final Finder pay = find.textContaining('كمل للدفع');
    await tester.ensureVisible(pay);
    await tester.pumpAndSettle();
    await tester.tap(pay);
    await tester.pumpAndSettle();
    final PaymentScreen screen =
        tester.widget<PaymentScreen>(find.byType(PaymentScreen));
    final DateTime today = DateTime.now();
    expect(
        screen.draft.startDate, DateTime(today.year, today.month, today.day));
    expect(screen.draft.planId, isNotEmpty);

    // Pay at the gym: no card form, and this route confirms the subscription.
    final Finder atGym = find.text('الدفع في الجيم');
    // The coupon card sits above the payment method now, so the method card is
    // below the fold and has to be scrolled to before it exists.
    await tester.dragUntilVisible(
      atGym,
      find.byType(ListView).first,
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();
    await tester.tap(atGym);
    await tester.pumpAndSettle();
    final Finder confirm = find.textContaining('أكّد الاشتراك');
    expect(confirm, findsOneWidget);
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(find.byType(ConfirmationScreen), findsOneWidget);
    final Member me = await api.currentMember();
    final Membership? active = await api.membership(me.id);
    final DateTime day = DateTime(today.year, today.month, today.day);
    expect(active, isNotNull);
    expect(active!.startedAt, day);
    expect(active.gymId, 'iron-house');

    // What the member sees: home carries that membership, active and unfrozen.
    final HomeFeed feed = await api.homeFeed();
    expect(feed.membership, isNotNull);
    expect(feed.membership!.startedAt, day);
    expect(feed.membership!.status, MembershipStatus.active);
  });

  test('a confirmed subscription becomes the account own membership', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('fresh@example.com', name: 'عضو جديد');
    final Member me = await api.currentMember();
    await api.setHomeGym(memberId: me.id, gymId: 'iron-house');
    expect(await api.membership(me.id), isNull);

    final DateTime now = DateTime.now();
    final DateTime day = DateTime(now.year, now.month, now.day);
    await api.createBooking(BookingRequest(
      gymId: 'iron-house',
      branchId: 'iron-zamalek',
      planId: 'm',
      startDate: day,
      paymentMethod: PaymentMethod.atGym,
    ));

    final Membership? active = await api.membership(me.id);
    expect(active, isNotNull);
    expect(active!.startedAt, day);
    expect(active.gymId, 'iron-house');

    // Another account has none, and a second purchase does not replace the
    // membership already held.
    await api.setActiveAccount('other@example.com');
    expect(await api.membership((await api.currentMember()).id), isNull);
    await api.setActiveAccount('fresh@example.com');
    await api.createBooking(BookingRequest(
      gymId: 'iron-house',
      branchId: 'iron-zamalek',
      planId: 'd',
      startDate: day.add(const Duration(days: 1)),
      paymentMethod: PaymentMethod.atGym,
    ));
    final Membership? still = await api.membership(me.id);
    expect(still!.startedAt, day);
  });
}
