// Subscribing to a gym is the premium line, and a subscription survives a
// sign-in even when the account write did not land.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:gym_reach/data/subscription_store.dart';
import 'package:gym_reach/features/booking/subscription_gate_screen.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/models/member_subscription.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MockApiClient> _fresh() async {
  final MockApiClient api = MockApiClient(latency: Duration.zero);
  // The owner sets the platform's free period, so that is the account that
  // turns it off first: a new account starts with thirty free days, and this is
  // the account that has none.
  await api.setActiveAccount('owner@example.com', name: 'صاحب المنصة');
  await OwnerRecord().set('owner@example.com');
  await api.setFreePeriod(days: 0, openEnded: false);
  await api.setActiveAccount('gate@example.com', name: 'عضو');
  return api;
}

Future<Booking> _subscribe(MockApiClient api) => api.createBooking(
      BookingRequest(
        gymId: 'iron-house',
        branchId: 'iron-zamalek',
        planId: 'm',
        startDate: DateTime.now(),
        paymentMethod: PaymentMethod.atGym,
      ),
    );

Widget _wrap(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

/// A store that is always down, like a database with no session.
class _DeadStore implements SubscriptionStore {
  @override
  Future<void> add(MemberSubscription row) async => throw StateError('down');

  @override
  Future<void> cancelNewest(String memberId, String gymId, DateTime at) async =>
      throw StateError('down');

  @override
  Future<List<MemberSubscription>> read(String memberId) async =>
      throw StateError('down');

  @override
  Future<void> write(List<MemberSubscription> rows) async =>
      throw StateError('down');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a free account cannot subscribe to a gym', () async {
    final MockApiClient api = await _fresh();
    expect((await api.entitlements()).isPremium, isFalse);
    expect(() => _subscribe(api), throwsStateError);
  });

  test('premium opens the subscription', () async {
    final MockApiClient api = await _fresh();
    await api.activateGrant(Grant.premium);
    expect((await api.entitlements()).isPremium, isTrue);
    final Booking booking = await _subscribe(api);
    expect(booking.gymId, 'iron-house');
  });

  testWidgets('the subscribe route shows the gate, not the payment screen',
      (WidgetTester tester) async {
    final MockApiClient api = await _fresh();
    await tester.pumpWidget(_wrap(
      SubscriptionGateScreen(api: api, gymId: 'iron-house'),
    ));
    await tester.pumpAndSettle();

    expect(find.text('افتح الخطة المدفوعة'), findsOneWidget);
    expect(find.text('الاشتراك محتاج الخطة المدفوعة'), findsOneWidget);
  });

  testWidgets('with premium, the same route opens the subscription',
      (WidgetTester tester) async {
    final MockApiClient api = await _fresh();
    await api.activateGrant(Grant.premium);
    await tester.pumpWidget(_wrap(
      SubscriptionGateScreen(api: api, gymId: 'iron-house'),
    ));
    await tester.pumpAndSettle();

    expect(find.text('افتح الخطة المدفوعة'), findsNothing);
  });

  test('a subscription is kept on the device even when the database is down',
      () async {
    final LayeredSubscriptionStore store = LayeredSubscriptionStore(
      local: PrefsSubscriptionStore(),
      remote: _DeadStore(),
    );
    await store.add(MemberSubscription(
      memberId: 'm-1',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      startedAt: DateTime(2026, 12, 25),
      endsAt: DateTime(2027, 1, 24),
    ));

    // A fresh process over the same device storage: what he sees after signing
    // in again.
    final List<MemberSubscription> rows =
        await LayeredSubscriptionStore(local: PrefsSubscriptionStore()).read('m-1');
    expect(rows, hasLength(1));
    expect(rows.first.gymId, 'iron-house');
  });

  test('the database copy is merged in, once, when it answers', () async {
    final MemorySubscriptionStore remote = MemorySubscriptionStore();
    final LayeredSubscriptionStore store = LayeredSubscriptionStore(
      local: PrefsSubscriptionStore(),
      remote: remote,
    );
    await store.add(MemberSubscription(
      memberId: 'm-1',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      startedAt: DateTime(2026, 12, 25),
      endsAt: DateTime(2027, 1, 24),
    ));
    // The same period arriving again from the other copy is not a second one.
    await remote.add(MemberSubscription(
      memberId: 'm-1',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      startedAt: DateTime(2026, 12, 25),
      endsAt: DateTime(2027, 1, 24),
    ));
    expect(await store.read('m-1'), hasLength(1));
  });
}
