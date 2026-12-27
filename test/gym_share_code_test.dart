// Item 17, the share code: a member who joins with a gym's code is attributed
// to that gym, the gym sees who used it and who it has rewarded, and the reward
// is a points entry the member can see.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/account/my_points_screen.dart';
import 'package:gym_reach/models/gym_share.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/referral_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A session store that keeps nothing between tests.
class MemorySessionStore implements SessionStore {
  Session? _session;
  final Map<String, StoredAccount> _accounts = <String, StoredAccount>{};

  @override
  Future<Session?> read() async => _session;

  @override
  Future<void> write(Session session) async => _session = session;

  @override
  Future<void> clear() async => _session = null;

  @override
  Future<Map<String, StoredAccount>> readAccounts() async => _accounts;

  @override
  Future<void> writeAccount(StoredAccount account) async =>
      _accounts[account.email] = account;

  @override
  Future<void> removeAccount(String email) async => _accounts.remove(email);

}

void main() {
  _memberScreen();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a member joining with a gym code is attributed to that gym only',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String ironCode = await api.gymShareCode('iron-house');
    final String eliteCode = await api.gymShareCode('elite-gym');
    expect(ironCode, isNot(eliteCode));
    expect(ReferralStore.isGymCode(ironCode), isTrue);

    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: MemorySessionStore());
    await auth.signUp(
      name: 'محمود',
      email: 'mahmoud@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
      referralCode: ironCode,
    );

    final List<dynamic> iron = await api.gymShareSignups('iron-house');
    expect(iron.length, 1);
    expect(iron.single.email, 'mahmoud@example.com');
    expect(await api.gymShareSignups('elite-gym'), isEmpty);
  });

  test('the gym rewards one of them and the member can see the points',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String code = await api.gymShareCode('iron-house');
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: MemorySessionStore());
    await auth.signUp(
      name: 'محمود',
      email: 'mahmoud@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
      referralCode: code,
    );

    // The gym's account does the rewarding.
    await api.setActiveAccount('iron.house@gymreach.test');
    final int total = await api.rewardGymShareMember(
        gymId: 'iron-house', email: 'mahmoud@example.com', points: 30);
    expect(total, 30);
    final List<dynamic> rows = await api.gymShareSignups('iron-house');
    expect(rows.single.points, 30);

    // And the member sees what he was given.
    expect(await api.memberGymPoints('mahmoud@example.com'), 30);
    expect(await api.memberGymPoints('someone-else@example.com'), 0);
  });

  test('a member cannot hand out a gym\'s points', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('mahmoud@example.com');
    await expectLater(
      api.rewardGymShareMember(
          gymId: 'iron-house', email: 'mahmoud@example.com', points: 10),
      throwsA(isA<StateError>()),
    );
  });
}

// The member's own screen: per gym, the balance and the entries behind it.
void _memberScreen() {
  testWidgets('نقاطي lists each gym with its balance and its entries',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String code = await api.gymShareCode('iron-house');
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: MemorySessionStore());
    await auth.signUp(
      name: 'محمود',
      email: 'mahmoud@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
      referralCode: code,
    );
    await api.setActiveAccount('iron.house@gymreach.test');
    await api.rewardGymShareMember(
        gymId: 'iron-house', email: 'mahmoud@example.com', points: 30);
    await api.rewardGymShareMember(
        gymId: 'iron-house', email: 'mahmoud@example.com', points: 10);

    // The member signs in and opens his own screen.
    await api.setActiveAccount('mahmoud@example.com', name: 'محمود');
    final List<GymPointsEntry> entries = await api.memberGymPointEntries();
    expect(entries.length, 2);
    expect(entries.first.gymName, 'أيرون هاوس');

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: MyPointsScreen(api: api),
      ),
    ));
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      tester.takeException();
    }
    expect(find.byKey(const Key('my-points-total-iron-house')), findsOneWidget);
    expect(find.text('40 نقطة'), findsOneWidget);
    expect(find.textContaining('+30 نقطة من أيرون هاوس'), findsOneWidget);
    // The marked place for the stars work is on the same screen.
    expect(find.byKey(const Key('my-points-gold-placeholder')), findsOneWidget);
  });
}
