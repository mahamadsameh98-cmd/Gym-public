// «تواصل مع الإدارة»: the way out of the application form when someone is
// stuck.
//
// The number is not in the repository, so the button is absent until one is
// given. These tests hold both states: with a target the button exists and
// carries exactly that target, and with none it is not drawn at all. They also
// hold that no number is printed on the screen, which was his rule.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/support_links.dart';
import 'package:gym_reach/features/dashboards/provider_application_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final MockApiClient api = MockApiClient(latency: Duration.zero);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext _, Widget? child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: ProviderApplicationScreen(api: api),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SupportLinks.testTarget = null;
  });
  tearDown(() => SupportLinks.testTarget = null);

  testWidgets('the shipped build carries the platform number', (tester) async {
    expect(SupportLinks.adminConfigured, isTrue);
    expect(SupportLinks.adminPhone, '201000000000',
        reason: 'the number he gave, in international form');
    await _pump(tester);
    expect(find.byKey(const Key('apply-contact-admin')), findsOneWidget);
    // The number opens the chat and is not printed on the screen.
    expect(find.textContaining('201000000000'), findsNothing);
    expect(find.textContaining('1000000000'), findsNothing);
    expect(find.textContaining('wa.me'), findsNothing);
  });

  testWidgets('with no target there is no button, and that is the state',
      (tester) async {
    // A build that was given nothing stands in here as an empty target.
    SupportLinks.testTarget = '';
    expect(SupportLinks.adminConfigured, isFalse);
    await _pump(tester);
    expect(find.byKey(const Key('apply-contact-admin')), findsNothing);
    expect(find.text('تواصل مع الإدارة'), findsNothing);
  });

  testWidgets('with a target the button exists and carries it',
      (tester) async {
    SupportLinks.testTarget = 'https://wa.me/201000000000';
    expect(SupportLinks.adminConfigured, isTrue);
    expect(SupportLinks.adminPhone, '201000000000',
        reason: 'a plain wa.me link opens the app with that number');

    await _pump(tester);
    expect(find.byKey(const Key('apply-contact-admin')), findsOneWidget);
    expect(find.text('تواصل مع الإدارة'), findsOneWidget);
    // The number is in the link and nowhere on the screen.
    expect(find.textContaining('201000000000'), findsNothing);
    expect(find.textContaining('wa.me'), findsNothing);
  });

  test('a masked short link is opened as a link, with no number to dial', () {
    SupportLinks.testTarget = 'https://wa.me/message/ABCDEFGHIJK';
    expect(SupportLinks.adminConfigured, isTrue);
    expect(SupportLinks.adminPhone, isEmpty);
    expect(SupportLinks.adminWeb, 'https://wa.me/message/ABCDEFGHIJK');
    SupportLinks.testTarget = null;
  });
}
