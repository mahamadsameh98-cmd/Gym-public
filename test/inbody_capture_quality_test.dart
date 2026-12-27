// The refusal is a card on the capture screen: it names the fault, offers a
// retake, and keeps the way past it open. The screen's judgement itself is
// covered in capture_quality_test.dart; this covers what the member sees.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/capture_quality.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_capture_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _screen(CaptureScore? score) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: InBodyCaptureScreen(
          api: MockApiClient(latency: Duration.zero),
          memberId: 'GR-1',
          previewScore: score,
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final CaptureVerdict verdict in <CaptureVerdict>[
    CaptureVerdict.blurry,
    CaptureVerdict.glare,
  ]) {
    testWidgets('a ${verdict.name} photo is a question, not a wall',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 1900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_screen(CaptureScore(
        verdict: verdict,
        sharpness: 70,
        glareFraction: 0.4,
        width: 480,
        height: 640,
      )));
      await tester.pump();

      expect(find.byKey(const Key('inbody-quality-title')), findsOneWidget);
      expect(find.byKey(const Key('inbody-quality-retake')), findsOneWidget);
      // The way past it is always there.
      expect(find.byKey(const Key('inbody-quality-anyway')), findsOneWidget);
      expect(find.text('اقراها زي ما هي'), findsOneWidget);
      // And the manual path stays open underneath.
      expect(find.text('اكتب الأرقام بنفسي'), findsOneWidget);
    });
  }

  testWidgets('a good photo shows no refusal at all', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(_screen(null));
    await tester.pump();
    expect(find.byKey(const Key('inbody-quality-title')), findsNothing);
  });
}
