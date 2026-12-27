// The full-screen ad itself: five seconds before there is any way out, a
// speaker control on a video, and the words readable when the picture is not.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/ads/full_screen_ad.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

SponsoredAd _ad({AdMedia media = AdMedia.image, String video = ''}) =>
    SponsoredAd(
      id: 'AD-1',
      gymId: 'iron-house',
      gymName: 'جيم حديد',
      headline: 'أسبوع مجاني لأول 20 مشترك',
      offer: 'سجّل النهاردة وابدأ بكرة.',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime.now().subtract(const Duration(days: 1)),
      endsAt: DateTime.now().add(const Duration(days: 10)),
      active: true,
      media: media,
      videoUrl: video,
    );

Future<void> _pump(WidgetTester tester, SponsoredAd ad) async {
  tester.view.physicalSize = const Size(430, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: FullScreenAdScreen(ad: ad, onOpenTarget: (_) {}),
    ),
  ));
  await tester.pump();
}

void main() {
  testWidgets('no way out for five seconds, then a close control', (tester) async {
    await _pump(tester, _ad());

    expect(find.byKey(const Key('ad-close')), findsNothing);
    expect(find.byKey(const Key('ad-gate')), findsOneWidget);
    expect(find.text('هيتقفل بعد 5 ثواني'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const Key('ad-close')), findsNothing,
        reason: 'three seconds in, still gated');

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.byKey(const Key('ad-close')), findsOneWidget);
    expect(find.byKey(const Key('ad-gate')), findsNothing);

    await tester.tap(find.byKey(const Key('ad-close')));
    await tester.pumpAndSettle();
  });

  testWidgets('the back gesture cannot skip the gate', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('open-ad'),
                onPressed: () =>
                    showFullScreenAd(context, _ad(), onOpenTarget: (_) {}),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('open-ad')));
    await tester.pumpAndSettle();
    expect(find.byType(FullScreenAdScreen), findsOneWidget);

    final NavigatorState nav =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    await nav.maybePop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(FullScreenAdScreen), findsOneWidget,
        reason: 'the screen refuses to pop before the gate');

    // Once the gate opens the same gesture closes it.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    await nav.maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(FullScreenAdScreen), findsNothing);
  });

  testWidgets('a video carries a speaker control at the top', (tester) async {
    await _pump(tester, _ad(media: AdMedia.video, video: 'https://x/y.mp4'));
    expect(find.byKey(const Key('ad-speaker')), findsOneWidget);
  });

  testWidgets('the words are there even with no picture', (tester) async {
    await _pump(tester, _ad());
    expect(find.text('أسبوع مجاني لأول 20 مشترك'), findsOneWidget);
    expect(find.text('إعلان مدفوع'), findsOneWidget);
  });
}
