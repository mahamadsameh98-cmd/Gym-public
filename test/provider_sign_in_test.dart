import 'package:shared_preferences/shared_preferences.dart';
// An invite makes the account, and the address opens it.
//
// The bug this guards: an invited provider landed on a demo provider's
// dashboard, so a brand new gym opened onto the demo coach's money and clients.
// These tests drive the real gate and the real dashboard.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/provider_dashboard.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
/// The admin operations ask the owner record. A test that reviews, suspends or
/// invites is the owner doing it, so it records the owner first; the applicant
/// account it switches back to stays an ordinary account.
const String _ownerAddress = 'member@example.com';

Future<void> _asOwner(MockApiClient api) async {
  await OwnerRecord().set(_ownerAddress);
  await api.setActiveAccount(_ownerAddress, name: 'محمد');
}


Widget _harness(Widget child) {
  return TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: child,
    ),
  );
}

/// The dashboard has no repeating animation, but the loading spinner does, so
/// settle by hand: two frames and a short advance are enough for the futures.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  // The device is owned: the admin operations ask the owner record.
  setUp(() => OwnerRecord().set('member@example.com'));
  test('an invite makes the account: the address opens its own dashboard',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    final ProviderInvite invite = await api.inviteProvider(
      phone: '01012345678',
      name: 'عمرو الشاذلي',
      email: 'Amr@PulseGym.app',
      kind: ProviderKind.gym,
      placement: 'المعادي',
    );

    final ProviderInvite? found = await api.providerFor('amr@pulsegym.app');
    expect(found?.id, invite.id);
    expect(found?.kind, ProviderKind.gym);

    final ProviderDashboard d = await api.providerDashboard(invite.providerId);
    expect(d.providerName, 'عمرو الشاذلي');
    expect(d.kind, ProviderKind.gym);
    expect(d.activeClients, 0);
    expect(d.today, isEmpty);
    expect(d.members, isEmpty);
    expect(d.isEmptyAccount, isTrue);
  });

  test('a member address is not a provider', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    expect(await api.providerFor('someone@example.com'), isNull);
  });

  test('the demo providers keep their own data', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final ProviderDashboard coach = await api.providerDashboard('c-ahmed');
    expect(coach.providerName, 'أحمد شعبان');
    expect(coach.kind, ProviderKind.coach);
    final ProviderDashboard nut = await api.providerDashboard('n-sara');
    expect(nut.providerName, 'سارة منير');
    expect(nut.kind, ProviderKind.nutritionist);
  });

  testWidgets('an invited address lands on the provider dashboard, not the app',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    await api.inviteProvider(
      phone: '01012345678',
      name: 'عمرو الشاذلي',
      email: 'amr@pulsegym.app',
      kind: ProviderKind.coach,
      placement: 'المعادي',
    );

    bool signedOut = false;
    await tester.pumpWidget(_harness(ProviderGate(
      api: api,
      session: const Session(
        memberId: 'm-9',
        email: 'amr@pulsegym.app',
        name: 'عمرو',
      ),
      signedIn: const Text('member app'),
      onSignOut: () => signedOut = true,
    )));
    await _settle(tester);

    expect(find.text('member app'), findsNothing);
    expect(find.text('لوحة المدرب'), findsOneWidget);
    expect(find.text('عمرو الشاذلي'), findsOneWidget);
    // A brand new account says so instead of showing the demo coach's clients.
    expect(find.text('الحساب اتفعّل'), findsOneWidget);
    expect(find.text('محمد سامح'), findsNothing);

    await tester.tap(find.byIcon(Icons.logout));
    await _settle(tester);
    expect(signedOut, isTrue);
  });

  testWidgets('a gym invite opens a gym dashboard, not a coach one',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    await api.inviteProvider(
      phone: '01012345678',
      name: 'باور جيم',
      email: 'owner@powergym.app',
      kind: ProviderKind.gym,
      placement: 'مدينة نصر',
    );

    await tester.pumpWidget(_harness(ProviderGate(
      api: api,
      session: const Session(
        memberId: 'm-10',
        email: 'owner@powergym.app',
        name: 'باور جيم',
      ),
      signedIn: const Text('member app'),
      onSignOut: () {},
    )));
    await _settle(tester);

    expect(find.text('لوحة الجيم'), findsOneWidget);
    expect(find.text('لوحة المدرب'), findsNothing);
    expect(find.text('أعضاء نشطين'), findsOneWidget);
  });

  testWidgets('a member address gets the member app',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_harness(ProviderGate(
      api: api,
      session: const Session(
        memberId: 'm-1',
        email: 'mohamed@gymreach.app',
        name: 'محمد سامح',
      ),
      signedIn: const Text('member app'),
      onSignOut: () {},
    )));
    await _settle(tester);

    expect(find.text('member app'), findsOneWidget);
    expect(find.byIcon(Icons.logout), findsNothing);
  });
}
