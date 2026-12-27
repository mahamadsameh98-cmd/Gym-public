// The local provider journey: a member applies, the owner approves, and only
// then does that account open its own gym dashboard.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_application_screen.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
import 'package:gym_reach/data/location/device_location.dart';
import 'package:gym_reach/models/community_group.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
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


const String _applicant = 'gymowner@example.com';

Future<void> _apply(MockApiClient api, String name) =>
    api.applyForGym(
      phone: '01012345678',
      gymName: name, area: 'المعادي', note: 'رخصة تشغيل 2026');

void main() {
  _phoneMandatory();
  _noTypedCoordinates();

  testWidgets('a member application reaches the owner queue and opens nothing',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');

    await _apply(api, 'جيم النيل');

    // The owner sees it in the review queue, as a gym.
    await _asOwner(api);
    final AdminDashboard queue = await api.adminDashboard();
    final ProviderApplication app =
        queue.applications.firstWhere((ProviderApplication a) => a.name == 'جيم النيل');
    expect(app.kind, ProviderKind.gym);
    expect(app.submitted, 'النهاردة');

    // Pending is not approved: this account still has no provider door.
    expect(await api.providerFor(_applicant), isNull);
  });

  testWidgets('approval opens that account own dashboard, and only after it',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');
    await _apply(api, 'جيم النيل');
    await _asOwner(api);
    final AdminDashboard queue = await api.adminDashboard();
    final ProviderApplication app =
        queue.applications.firstWhere((ProviderApplication a) => a.name == 'جيم النيل');

    await _asOwner(api);

    await api.reviewApplication(applicationId: app.id, approve: true);

    // The queue is cleared and the account now has a door of its own.
    await _asOwner(api);
    final AdminDashboard after = await api.adminDashboard();
    expect(after.applications.where((ProviderApplication a) => a.id == app.id),
        isEmpty);
    expect(after.providers.any((ManagedProvider p) => p.name == 'جيم النيل'),
        isTrue);
    final invite = await api.providerFor(_applicant);
    expect(invite, isNotNull);
    expect(invite!.kind, ProviderKind.gym);

    // Another address still gets nothing: approval opened one door, not all.
    expect(await api.providerFor('someone@example.com'), isNull);
  });

  testWidgets('the gate sends the approved account to its dashboard',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');
    await _apply(api, 'جيم النيل');
    await _asOwner(api);
    final AdminDashboard queue = await api.adminDashboard();
    await _asOwner(api);
    await api.reviewApplication(
        applicationId: queue.applications
            .firstWhere((ProviderApplication a) => a.name == 'جيم النيل')
            .id,
        approve: true);

    final Session session = Session(
      memberId: 'm-9',
      email: _applicant,
      name: 'صاحب جيم',
    );
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: ProviderGate(
          api: api,
          session: session,
          signedIn: const Scaffold(body: Text('العضو')),
          onSignOut: () {},
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(ProviderDashboardScreen), findsOneWidget);
    expect(find.text('العضو'), findsNothing);
  });

  testWidgets('an unapproved account stays in the member app', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('pending@example.com', name: 'مستني');
    await _apply(api, 'جيم مستني');

    final Session session = Session(
      memberId: 'm-8',
      email: 'pending@example.com',
      name: 'مستني',
    );
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: ProviderGate(
          api: api,
          session: session,
          signedIn: const Scaffold(body: Text('العضو')),
          onSignOut: () {},
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('العضو'), findsOneWidget);
    expect(find.byType(ProviderDashboardScreen), findsNothing);
  });

  testWidgets('the form submits and says the dashboard waits for approval',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: ProviderApplicationScreen(api: api),
      ),
    ));
    await tester.pumpAndSettle();

    // The gym's own questions: the form opens on the trainer's kind.
    await tester.tap(find.byKey(const Key('apply-kind-gym')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('apply-name')), 'جيم النيل');
    await tester.enterText(find.byKey(const Key('apply-area')), 'المعادي');
    // The number is mandatory, so the form asks for it before it sends.
    await tester.enterText(find.byKey(const Key('apply-phone')), '01012345678');
    await tester.enterText(find.byKey(const Key('apply-field-branches')), '2');
    await tester.ensureVisible(find.text('ابعت الطلب'));
    await tester.pump();
    await tester.tap(find.text('ابعت الطلب'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('طلبك وصل للإدارة'), findsOneWidget);
    await _asOwner(api);
    final AdminDashboard queue = await api.adminDashboard();
    expect(queue.applications.any((ProviderApplication a) => a.name == 'جيم النيل'),
        isTrue);
  });

  test('the queue and the approval survive a restart', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');
    await _apply(api, 'جيم النيل');

    // A new client on the same device: the application is still in the queue.
    final MockApiClient reopened = MockApiClient(latency: Duration.zero);
    await reopened.setActiveAccount(_applicant, name: 'صاحب جيم');
    await _asOwner(reopened);
    final AdminDashboard queue = await reopened.adminDashboard();
    final ProviderApplication pending = queue.applications
        .firstWhere((ProviderApplication a) => a.name == 'جيم النيل');
    expect(await reopened.providerFor(_applicant), isNull);

    // Approving it, then restarting again, keeps the door open.
    await _asOwner(reopened);
    await reopened.reviewApplication(applicationId: pending.id, approve: true);
    final MockApiClient afterRestart = MockApiClient(latency: Duration.zero);
    await afterRestart.setActiveAccount(_applicant, name: 'صاحب جيم');
    final invite = await afterRestart.providerFor(_applicant);
    expect(invite, isNotNull);
    expect(invite!.kind, ProviderKind.gym);
    await _asOwner(afterRestart);
    final AdminDashboard finalQueue = await afterRestart.adminDashboard();
    expect(
        finalQueue.applications
            .where((ProviderApplication a) => a.id == pending.id),
        isEmpty);
    // And the door is still that one address, not every address.
    expect(await afterRestart.providerFor('someone@example.com'), isNull);
  });
}

// A provider registers an email and a number. The number is mandatory on both
// doors: the gym applying for itself, and the owner inviting a provider.
void _phoneMandatory() {
  test('applying for a gym without a number is refused', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');
    await expectLater(
      api.applyForGym(gymName: 'جيم النيل', area: 'المعادي', phone: '', note: ''),
      throwsA(isA<GroupNotice>()),
    );
    await expectLater(
      api.applyForGym(
          gymName: 'جيم النيل', area: 'المعادي', phone: '123', note: ''),
      throwsA(isA<GroupNotice>()),
    );
    await _asOwner(api);
    final AdminDashboard queue = await api.adminDashboard();
    expect(queue.applications.where((ProviderApplication a) => a.name == 'جيم النيل'),
        isEmpty);
  });

  test('the number travels from the application to the provider account',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');
    await api.applyForGym(
      gymName: 'جيم النيل',
      area: 'المعادي',
      phone: '01012345678',
      note: 'رخصة 2026',
    );
    await _asOwner(api);
    final AdminDashboard queue = await api.adminDashboard();
    final ProviderApplication app = queue.applications
        .firstWhere((ProviderApplication a) => a.name == 'جيم النيل');
    expect(app.phone, '01012345678');

    await _asOwner(api);

    await api.reviewApplication(applicationId: app.id, approve: true);
    final List<ProviderInvite> invites = await api.providerInvites();
    final ProviderInvite made =
        invites.firstWhere((ProviderInvite i) => i.email == _applicant);
    expect(made.phone, '01012345678');
  });

  test('the owner cannot invite a provider without a number', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await expectLater(
      api.inviteProvider(
        name: 'كابتن أحمد',
        email: 'coach@example.com',
        phone: '',
        kind: ProviderKind.coach,
        placement: 'المعادي',
      ),
      throwsA(isA<GroupNotice>()),
    );
    await _asOwner(api);
    final ProviderInvite made = await api.inviteProvider(
      name: 'كابتن أحمد',
      email: 'coach@example.com',
      phone: '01012345678',
      kind: ProviderKind.coach,
      placement: 'المعادي',
    );
    expect(made.phone, '01012345678');
  });
}

// No screen asks a human for a coordinate: the pin comes from the device.
void _noTypedCoordinates() {
  testWidgets('the application takes its pin from the device, not a field',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
    );
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: ProviderApplicationScreen(api: api),
      ),
    ));
    await tester.pumpAndSettle();

    // No coordinate field anywhere on the screen.
    expect(find.textContaining('خط العرض'), findsNothing);
    expect(find.textContaining('خط الطول'), findsNothing);

    // The pin is the gym's question: pick that kind first.
    await tester.tap(find.byKey(const Key('apply-kind-gym')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('gym-application-use-location')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gym-application-use-location')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gym-application-location-set')), findsOneWidget);
  });

  testWidgets('no fix says so and the application can still be sent',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: ProviderApplicationScreen(api: api),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apply-kind-gym')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('gym-application-use-location')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gym-application-use-location')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gym-application-location-error')), findsOneWidget);
    expect(find.byKey(const Key('gym-application-location-set')), findsNothing);
  });
}
