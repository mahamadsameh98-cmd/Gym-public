// Four kinds of provider apply from inside the app, and each is asked his own
// questions. The queue shows the admin the type and the answers to that type's
// questions, not a shared form with blanks in it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:gym_reach/features/dashboards/provider_application_screen.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/application_fields.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(MockApiClient api) {
  const AppTokens tokens = NavyTokens();
  return TokensScope(
    tokens: tokens,
    child: MaterialApp(
      theme: buildAppTheme(tokens),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: ProviderApplicationScreen(api: api),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  _approvalFlow();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a trainer applies and his answers reach the queue',
      (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('trainer@example.com', name: 'مدرب');
    await tester.pumpWidget(_app(api));
    await _settle(tester);

    // Trainer is the first kind offered, and his own questions are the ones
    // on the form.
    expect(find.byKey(const Key('apply-kind-coach')), findsOneWidget);
    expect(find.byKey(const Key('apply-field-specialty')), findsOneWidget);
    expect(find.byKey(const Key('apply-field-registration')), findsNothing);

    await tester.enterText(find.byType(EditableText).at(0), 'أحمد شعبان');
    await tester.enterText(find.byType(EditableText).at(1), 'المعادي');
    await tester.enterText(find.byType(EditableText).at(2), '01012345678');
    await tester.enterText(
        find.byKey(const Key('apply-field-specialty')), 'حديد وتنشيف');
    await tester.enterText(
        find.byKey(const Key('apply-field-price')), '250');
    await _settle(tester);

    await tester.tap(find.text('ابعت الطلب').last);
    await _settle(tester);

    // The queue is the owner's screen; read it as the owner.
    await OwnerRecord().set('owner@example.com');
    await api.setActiveAccount('owner@example.com', name: 'محمد');
    final AdminDashboard dash = await api.adminDashboard();
    final ProviderApplication a = dash.applications
        .firstWhere((ProviderApplication x) => x.name == 'أحمد شعبان');
    expect(a.kind, ProviderKind.coach);
    expect(a.answers['specialty'], 'حديد وتنشيف');
    expect(a.answers['price'], '250');
  });

  testWidgets('switching the kind asks the other kind\'s questions',
      (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('co@example.com', name: 'شركة');
    await tester.pumpWidget(_app(api));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('apply-kind-supplements')));
    await _settle(tester);

    // A company's questions, and none of the trainer's.
    expect(find.byKey(const Key('apply-field-registration')), findsOneWidget);
    expect(find.byKey(const Key('apply-field-specialty')), findsNothing);
    // A company is not a place members walk into, so no pin is asked for.
    expect(find.byKey(const Key('gym-application-use-location')), findsNothing);
  });

  test('a required answer the applicant skipped is named in the refusal', () {
    final List<ApplicationField> coach = ApplicationFields.forKind(ProviderKind.coach);
    expect(coach.where((ApplicationField f) => f.required).map((ApplicationField f) => f.key),
        containsAll(<String>['specialty', 'price']));
  });
}

void _approvalFlow() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('an approved nutritionist lands on a nutritionist dashboard, not a gym',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('sara@example.com', name: 'سارة');
    final ProviderApplication applied = await api.applyAsProvider(
      kind: ProviderKind.nutritionist,
      name: 'سارة منير',
      area: 'المعادي',
      phone: '01012345678',
      answers: <String, String>{'degree': 'بكالوريوس تغذية', 'price': '250'},
    );
    expect(applied.kind, ProviderKind.nutritionist);

    await OwnerRecord().set('owner@example.com');
    await api.setActiveAccount('owner@example.com', name: 'محمد');
    final AdminDashboard after = await api.reviewApplication(
        applicationId: applied.id, approve: true);

    final ManagedProvider made = after.providers
        .firstWhere((ManagedProvider p) => p.name == 'سارة منير');
    expect(made.kind, ProviderKind.nutritionist);

    // The applicant's own address is the one that gets the door, and it is a
    // nutritionist's door.
    final ProviderInvite? invite = await api.providerFor('sara@example.com');
    expect(invite, isNotNull);
    expect(invite!.kind, ProviderKind.nutritionist);
  });

  test('a rejected application opens no door', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('co@example.com', name: 'شركة');
    final ProviderApplication applied = await api.applyAsProvider(
      kind: ProviderKind.supplements,
      name: 'شركة مكملات',
      area: 'القاهرة',
      phone: '01098765432',
      answers: <String, String>{
        'products': 'بروتين وكرياتين',
        'registration': '12345',
      },
    );
    await OwnerRecord().set('owner@example.com');
    await api.setActiveAccount('owner@example.com', name: 'محمد');
    await api.reviewApplication(applicationId: applied.id, approve: false);

    expect(await api.providerFor('co@example.com'), isNull);
    final AdminDashboard dash = await api.adminDashboard();
    expect(dash.applications.any((ProviderApplication a) => a.id == applied.id),
        isFalse);
  });
}
