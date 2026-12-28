// The screen that asks before the picture leaves the phone: it names the
// company, it says what may happen to the picture, and «لأ» is a real answer.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/inbody/ai_consent_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: home,
      ),
    );

void main() {
  testWidgets('it says where the picture goes and what it may be used for',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(const AiConsentScreen()));
    expect(find.textContaining('ذكاء اصطناعي من جوجل'), findsOneWidget);
    expect(find.textContaining('تحسين نماذجهم'), findsOneWidget);
    expect(find.textContaining('بيتقص قبل الإرسال'), findsOneWidget);
    expect(find.textContaining('مش بتتبعت خالص'), findsOneWidget);
    expect(find.byKey(const Key('ai-consent-accept')), findsOneWidget);
    expect(find.byKey(const Key('ai-consent-decline')), findsOneWidget);
  });

  testWidgets('yes comes back as true and no as false',
      (WidgetTester tester) async {
    bool? answer;
    await tester.pumpWidget(_app(Builder(
      builder: (BuildContext context) => TextButton(
        onPressed: () async {
          answer = await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(builder: (_) => const AiConsentScreen()),
          );
        },
        child: const Text('ask'),
      ),
    )));
    await tester.tap(find.text('ask'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-consent-decline')));
    await tester.pumpAndSettle();
    expect(answer, isFalse);

    await tester.tap(find.text('ask'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-consent-accept')));
    await tester.pumpAndSettle();
    expect(answer, isTrue);
  });
}
