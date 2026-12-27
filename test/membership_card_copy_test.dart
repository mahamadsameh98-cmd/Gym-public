// The card says one thing, in one voice.
//
// Three faults this guards, all of them the same shape: two parts of one screen
// answering the same question differently. The header said the card is what
// gets him into the gym while the card said it is not an entry pass; the
// attendance block said the visit records itself and then offered a filled
// emerald button to record it; and two QR codes sat on the screen with the text
// pointing at "the code above".
//
// The copy is checked here, not only the behaviour, because each of those was a
// sentence that was true on its own and false next to its neighbour.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/membership_card/membership_card_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/app_button.dart';
import 'package:gym_reach/widgets/member_code_screen.dart';
import 'package:gym_reach/widgets/qr_placeholder.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, MockApiClient api) async {
  tester.view.physicalSize = const Size(1080, 2600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(540, 1300)),
        child: MembershipCardScreen(api: api, onOpenGym: (String _) {}),
      ),
    ),
  ));
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the header and the card make the same claim about entry',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.subscribe(gymId: 'iron-house', planId: 'm');
    await _pump(tester, api);

    // Entry needs his confirmation, and both lines say so.
    expect(find.text('بتدخل بيه بعد ما تأكد على تليفونك'), findsOneWidget);
    expect(find.textContaining('صورة الكود مش تصريح دخول'), findsOneWidget);

    // The old header promised the card alone opened the door.
    expect(find.text('الكارت ده اللي بيدخلك الجيم'), findsNothing);
  });

  testWidgets('attendance is never described as recording itself',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.subscribe(gymId: 'iron-house', planId: 'm');
    await _pump(tester, api);

    expect(find.textContaining('لوحده'), findsNothing);
    expect(find.textContaining('بيتسجل بعد ما تأكد على تليفونك'), findsOneWidget);

    // The self check-in is the fallback, so it is the second choice and it says
    // when to use it.
    expect(find.text('سجّل حضورك من هنا'), findsOneWidget);
    expect(find.textContaining('لو القارئ اللي عند الباب مش شغال'), findsOneWidget);

    final AppButton button = tester.widget<AppButton>(
      find.ancestor(
        of: find.text('سجّل حضورك من هنا'),
        matching: find.byType(AppButton),
      ),
    );
    expect(button.tone, AppButtonTone.outline);
  });

  testWidgets('the code is dark on white, with a quiet zone, and opens full '
      'screen on a tap', (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.subscribe(gymId: 'iron-house', planId: 'm');
    await _pump(tester, api);

    final QrImageView qr = tester.widget<QrImageView>(find.byType(QrImageView));
    // A QR is dark on light. This one was light on the card's navy with its
    // quiet zone set to zero, which is why a reader returned nothing.
    expect(qr.backgroundColor, Colors.white);
    expect(qr.eyeStyle.color, Colors.black);
    expect(qr.dataModuleStyle?.color, Colors.black);
    expect(qr.padding, isNot(EdgeInsets.zero));

    await tester.tap(find.byKey(const Key('card-code-open')));
    await tester.pumpAndSettle();
    expect(find.byType(MemberCodeScreen), findsOneWidget);
    final QrImageView large =
        tester.widget<QrImageView>(find.byKey(const Key('member-code-large')));
    expect(large.size, greaterThan(qr.size ?? 0));
    // The same value, printed under the big code so a desk can type it.
    expect(find.byKey(const Key('member-code-value')), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byType(MemberCodeScreen), findsNothing);
  });

  testWidgets('one QR on the screen, and it is the card', (
    WidgetTester tester,
  ) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.subscribe(gymId: 'iron-house', planId: 'm');
    await _pump(tester, api);

    // The card's code is the only thing a door reads. The purchase's reference
    // number is text, so nothing on the screen asks "which code?".
    expect(find.byType(QrPlaceholder), findsOneWidget);
    // One drawn code in the whole screen: the card's. The purchase reference is
    // text, so there is no second square to choose between.
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('رقم الاشتراك'), findsOneWidget);
    expect(
      find.textContaining('مش كود بيتقرأ عند الباب'),
      findsOneWidget,
    );
  });
}

