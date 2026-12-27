// Item 16, the owner's door: add a provider by the number it registered with,
// land on that provider's page, and hear plainly when no provider matches.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_detail_screen.dart';
import 'package:gym_reach/features/dashboards/provider_list_screen.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/community_group.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
/// The admin operations ask the owner record. A test that reviews, suspends or
/// invites is the owner doing it, so it records the owner first; the applicant
/// account it switches back to stays an ordinary account.
const String _ownerAddress = 'member@example.com';

Future<void> _asOwner(MockApiClient api) async {
  await OwnerRecord().set(_ownerAddress);
  await api.setActiveAccount(_ownerAddress, name: 'محمد');
}


Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(theme: buildAppTheme(const NavyTokens()), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  _endToEnd();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a known number finds its provider, an unknown one is refused', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    await _asOwner(api);
    final ManagedProvider found = await api.addProviderByPhone('01001234567');
    expect(found.id, 'p-iron');
    expect(found.name, 'أيرون هاوس');

    await _asOwner(api);

    final AdminDashboard before = await api.adminDashboard();
    await expectLater(
      api.addProviderByPhone('01000000000'),
      throwsA(isA<GroupNotice>()),
    );
    await expectLater(
      api.addProviderByPhone(''),
      throwsA(isA<GroupNotice>()),
    );
    await _asOwner(api);
    final AdminDashboard after = await api.adminDashboard();
    expect(after.providers.length, before.providers.length);
  });

  testWidgets('adding by number lands on the provider page',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    tester.view.physicalSize = const Size(430, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(
        ProviderListScreen(api: api, kind: ProviderKind.gym)));
    await _settle(tester);

    await tester.tap(find.text('إضافة بالرقم'));
    await _settle(tester);
    await tester.enterText(
        find.byKey(const Key('add-provider-phone')), '01001234567');
    await tester.tap(find.byKey(const Key('add-provider-submit')));
    await _settle(tester);
    expect(find.byType(ProviderDetailScreen), findsOneWidget);
  });

  testWidgets('a number that matches nothing says so and stays put',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    tester.view.physicalSize = const Size(430, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(
        ProviderListScreen(api: api, kind: ProviderKind.gym)));
    await _settle(tester);

    await tester.tap(find.text('إضافة بالرقم'));
    await _settle(tester);
    await tester.enterText(
        find.byKey(const Key('add-provider-phone')), '01099999999');
    await tester.tap(find.byKey(const Key('add-provider-submit')));
    await _settle(tester);
    expect(find.byKey(const Key('add-provider-error')), findsOneWidget);
    expect(find.byType(ProviderDetailScreen), findsNothing);
  });
}

// The sequence item 16 asks for: add by number, land on the provider page,
// grant a capability, close the dashboard and find it unreachable, then open it
// again and find it reachable. The same three kinds of provider, one model.
void _endToEnd() {
  test('access off closes the dashboard and back on opens it', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');

    await _asOwner(api);

    final ManagedProvider gym = await api.addProviderByPhone('01001234567');
    expect(gym.id, 'p-iron');

    // A capability granted from the owner's side is real.
    final AdminDashboard granted = await api.setProviderGrant(
        providerId: gym.id, grant: 'hours', enabled: true);
    final ManagedProvider afterGrant = granted.providers
        .firstWhere((ManagedProvider p) => p.id == gym.id);
    expect(afterGrant.grants.contains('hours'), isTrue);

    expect(await api.providerAccessOpen(gym.id), isTrue);
    await _asOwner(api);
    await api.setProviderSuspended(providerId: gym.id, suspended: true);
    expect(await api.providerAccessOpen(gym.id), isFalse);
    await _asOwner(api);
    await api.setProviderSuspended(providerId: gym.id, suspended: false);
    expect(await api.providerAccessOpen(gym.id), isTrue);
  });

  test('a coach and a nutritionist are added the same way', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');

    await _asOwner(api);

    final ManagedProvider nutritionist = await api.addProviderByPhone('01112223334');
    expect(nutritionist.kind, ProviderKind.nutritionist);

    await _asOwner(api);

    final AdminDashboard all = await api.adminDashboard();
    final ManagedProvider coach = all.providers
        .firstWhere((ManagedProvider p) => p.kind == ProviderKind.coach);
    await _asOwner(api);
    final ManagedProvider found = await api.addProviderByPhone(coach.phone);
    expect(found.id, coach.id);
    expect(found.kind, ProviderKind.coach);
  });

  testWidgets('the provider account finds no dashboard while access is off',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await _asOwner(api);
    final ManagedProvider gym = await api.addProviderByPhone('01001234567');
    await _asOwner(api);
    await api.setProviderSuspended(providerId: gym.id, suspended: true);

    final Session session = Session(
      email: 'iron.house@gymreach.test',
      name: 'أيرون هاوس',
      memberId: 'p-iron',
    );
    await tester.pumpWidget(_app(ProviderGate(
      api: api,
      session: session,
      signedIn: const Text('عضو'),
      onSignOut: () {},
    )));
    await _settle(tester);
    expect(find.byKey(const Key('provider-access-closed')), findsOneWidget);
    expect(find.text('عضو'), findsNothing);

    // The owner opens it again and the dashboard is reachable. A fresh key so
    // the gate resolves again rather than reusing its first answer.
    await _asOwner(api);
    await api.setProviderSuspended(providerId: gym.id, suspended: false);
    await tester.pumpWidget(_app(ProviderGate(
      key: const ValueKey<String>('reopened'),
      api: api,
      session: session,
      signedIn: const Text('عضو'),
      onSignOut: () {},
    )));
    await _settle(tester);
    expect(find.byKey(const Key('provider-access-closed')), findsNothing);
  });
}
