// Home has to describe the member who is signed in: his own subscription, his
// own visit, and nothing he was forced to pick before he could browse.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/booking/booking_flow_screen.dart';
import 'package:gym_reach/features/home/customer_home_screen.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home, MockApiClient api, MockAuthService auth) => AuthScope(
      auth: auth,
      child: PaymentScope(
        payments: MockPaymentService(latency: Duration.zero),
        child: SyncScope(
          engine: MockSyncEngine(latency: Duration.zero),
          child: TokensScope(
            tokens: const NavyTokens(),
            child: PhotoScope(
              photo: ProfilePhoto(api),
              child: MaterialApp(
                theme: buildAppTheme(const NavyTokens()),
                home: home,
              ),
            ),
          ),
        ),
      ),
    );

Future<(MockApiClient, MockAuthService)> _member(String email) async {
  final MockApiClient api = MockApiClient(latency: Duration.zero);
  final MockAuthService auth = MockAuthService(latency: Duration.zero);
  await auth.signUp(
    email: email,
    password: 'Correct-Horse-9',
    name: 'عضو',
    area: 'المعادي',
    city: 'القاهرة',
  );
  await api.setActiveAccount(email, name: 'عضو');
  return (api, auth);
}

void main() {
  testWidgets('a member with no subscription browses without choosing a gym',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final (MockApiClient api, MockAuthService auth) =
        await _member('fresh@example.com');
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(
      CustomerHomeScreen(
        api: api,
        onOpenGym: (String _) {},
        onOpenCoach: (String _) {},
        onOpenAccount: () {},
      ),
      api,
      auth,
    ));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    // No prompt to pick a home gym, and no gym picked for him.
    expect(find.text('لسه ماختارتش جيمك'), findsNothing);
    expect(find.text('اختار جيمك'), findsNothing);
    // Whether he has a membership is the card's business now, not home's:
    // home says it once, on «كارتي», and a second place saying it is noise.
    expect(find.text('معندكش اشتراك شغال'), findsNothing);
    expect(find.text('استكشف الجيمات'), findsOneWidget);
    // Every paid card on screen at 360dp carries its label, and an overflow
    // here fails the test, so this pins the cards against a narrow phone
    // instead of a wide one. Three placements hold a live ad in the seed: the
    // top slot, the end slot, and the pop-up that opens once.
    expect(find.text('إعلان مدفوع'), findsNWidgets(3));
    expect(find.byKey(const Key('ad-slot-top')), findsOneWidget);
    expect(find.byKey(const Key('ad-slot-end')), findsOneWidget);
    // The middle ad in the seed was ended early, so its slot stays empty.
    expect(find.byKey(const Key('ad-slot-middle')), findsNothing);
    expect(find.text('بيانات تجريبية'), findsNWidgets(3));
    // Visits live in «تقدّمي» now, so home carries neither the count nor the
    // empty state that used to sit beside it.
    expect(find.text('لسه ما دخلتش جيم'), findsNothing);
    expect(find.textContaining('دخلت أيرون هاوس'), findsNothing);
  });

  testWidgets('a member with a real subscription and visit sees his own',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final (MockApiClient api, MockAuthService auth) =
        await _member('subscribed@example.com');

    final Booking booking = await api.createBooking(BookingRequest(
      gymId: 'iron-house',
      branchId: 'iron-zamalek',
      planId: 'm',
      startDate: DateTime.now(),
      paymentMethod: PaymentMethod.atGym,
    ));
    expect(booking.memberId, isNotEmpty);
    await api.checkIn(gymId: 'iron-house', gymName: 'أيرون هاوس');

    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(
      CustomerHomeScreen(
        api: api,
        onOpenGym: (String _) {},
        onOpenCoach: (String _) {},
        onOpenAccount: () {},
      ),
      api,
      auth,
    ));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    // Both facts moved off home: the subscription is on «كارتي» and the visit
    // is in «تقدّمي», so home shows neither.
    expect(find.textContaining('اشتراكك في أيرون هاوس'), findsNothing);
    expect(find.textContaining('دخلت أيرون هاوس'), findsNothing);
    expect(find.text('لسه ماختارتش جيمك'), findsNothing);
  });

  testWidgets('subscribing no longer needs a home gym picked first',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final (MockApiClient api, MockAuthService auth) =
        await _member('booking@example.com');
    expect((await api.currentMember()).homeGymId, isEmpty);
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(
      BookingFlowScreen(api: api, gymId: 'iron-house'),
      api,
      auth,
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    // The old door asked him to choose a gym before he could subscribe at the
    // gym he had already opened.
    expect(find.text('اختار جيمك الأول'), findsNothing);
    expect(find.text('اشترك في الجيم'), findsOneWidget);
  });
}
