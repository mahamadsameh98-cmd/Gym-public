// The «تقدّمي» tab: his goals first, then the InBody flow, then this month's
// visits and his training — in that order, from records, not by hand.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/progress/my_progress_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the tab leads with his goals, and the scan comes after',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: MyProgressScreen(api: MockApiClient(latency: Duration.zero)),
      ),
    ));
    await _settle(tester);

    // The goal card leads: it never asks for a camera. The scan card follows
    // it, because its button opens the camera and it was the first thing a
    // member who came to write down a goal met.
    final double goalTop = tester.getTopLeft(find.text('أهدافك')).dy;
    final double scanTop =
        tester.getTopLeft(find.text('تحليل الجسم (InBody)')).dy;
    expect(goalTop, lessThan(scanTop));

    // The scan entry, with its own button.
    expect(find.text('تحليل الجسم (InBody)'), findsOneWidget);
    expect(find.byKey(const Key('progress-scan')), findsOneWidget);
    // The month's visits, as a figure.
    expect(find.byKey(const Key('progress-visits')), findsOneWidget);
    // The other periods are context, not the headline.
    expect(find.textContaining('الشهر اللي فات'), findsOneWidget);
    // The goals card is here; the change block is gone, because the weight
    // chart tracks the same thing and a card that repeats a chart is noise.
    expect(find.text('أهدافك'), findsOneWidget);
    expect(find.text('اللي نزلته'), findsNothing);
    // Training moved here from home: the door to start one and the board of
    // the ones he finished.
    expect(find.byKey(const Key('progress-start-workout')), findsOneWidget);
    expect(find.byKey(const Key('progress-workout-board')), findsOneWidget);
  });

  testWidgets('the rest timer is on the tab the app actually opens',
      (WidgetTester tester) async {
    // The card was written into a screen the app never builds, and shipped
    // without being reachable. This is the test that would have caught it: the
    // tab the shell opens has to carry the timer.
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext _, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: MyProgressScreen(api: MockApiClient(latency: Duration.zero)),
      ),
    ));
    await _settle(tester);

    // The timer is a door now, not a clock sitting open on the tab.
    expect(find.byKey(const Key('rest-timer-button')), findsOneWidget);
    expect(find.byKey(const Key('rest-timer-card')), findsNothing);
    expect(find.byKey(const Key('water-button')), findsOneWidget);
    expect(find.byKey(const Key('water-card')), findsNothing);
  });
}
