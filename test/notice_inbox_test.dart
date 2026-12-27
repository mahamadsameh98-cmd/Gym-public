import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/notifications/notice_inbox_screen.dart';
import 'package:gym_reach/models/app_notice.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('booking events go to their member and gym, not other inboxes',
      () async {
    final api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member-a@example.com', name: 'أحمد');
    final a = await api.currentMember();
    final member = NoticeScope(NoticeRole.member, a.id);
    const gym = NoticeScope(NoticeRole.gym, 'iron-house');
    final booking = await api.createBooking(BookingRequest(
      gymId: gym.id,
      branchId: 'iron-zamalek',
      planId: 'm',
      startDate: DateTime.now().add(const Duration(days: 3)),
      paymentMethod: PaymentMethod.atGym,
    ));
    expect((await api.notices(member)).single.title, 'الاشتراك اتأكد');
    expect(
        (await api.notices(gym))
            .firstWhere((n) => n.title == 'الاشتراك اتأكد')
            .body,
        contains('أحمد'));
    expect(
        await api.notices(const NoticeScope(NoticeRole.gym, 'other')), isEmpty);
    await api.cancelBooking(booking.id);
    expect((await api.notices(member)).first.title, 'الاشتراك اتلغى');
    final id = (await api.notices(member)).first.id;
    await api.markNoticeRead(member, id);
    final reopened = MockApiClient(latency: Duration.zero);
    await reopened.setActiveAccount('member-a@example.com');
    expect((await reopened.notices(member)).first.read, isTrue);
    expect((await reopened.notices(gym)).first.read, isFalse);
    await reopened.setActiveAccount('member-b@example.com');
    expect(await reopened.notices(member), isEmpty);
    final b = await reopened.currentMember();
    expect(
        await reopened.notices(NoticeScope(NoticeRole.member, b.id)), isEmpty);
  });

  testWidgets('a real bell opens the saved events and read state updates',
      (tester) async {
    final api = _BellApi();
    const scope = NoticeScope(NoticeRole.member, 'sample');
    const tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
        tokens: tokens,
        child: MaterialApp(
          theme: buildAppTheme(tokens),
          builder: (_, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: Scaffold(body: NoticeBell(api: api, scope: scope)),
        )));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NoticeBell));
    await tester.pumpAndSettle();
    expect(find.text('جوه التطبيق وعلى الجهاز ده بس'), findsOneWidget);
    expect(find.text('الاشتراك اتأكد'), findsOneWidget);
    expect(find.text('جديد'), findsOneWidget);
    await tester.tap(find.text('الاشتراك اتأكد'));
    await tester.pumpAndSettle();
    expect(find.text('جديد'), findsNothing);
  });
}

class _BellApi extends MockApiClient {
  _BellApi() : super(latency: Duration.zero);
  AppNotice _row = AppNotice(
      id: 'booking',
      title: 'الاشتراك اتأكد',
      body: 'أيرون هاوس',
      at: DateTime(2026, 12, 12, 17));

  @override
  Future<List<AppNotice>> notices(NoticeScope scope) async => <AppNotice>[_row];

  @override
  Future<void> markNoticeRead(NoticeScope scope, String id) async =>
      _row = _row.asRead();
}
