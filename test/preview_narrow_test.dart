import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tool/preview.dart';

/// Every screen that was reported as overflowing on a 360dp-wide phone. A
/// RenderFlex overflow is a thrown FlutterError, so this fails the build
/// rather than showing a striped bar in a screenshot nobody zooms into.
const List<String> _screens = <String>[
  'plans',
  'plans-gym-offer',
  'plans-gym-prices',
  'gym-plans',
  'intake',
  'intake-closed',
  'follow-up',
  'chats',
  'coaches',
  'coach',
  'bookings',
  'bookings-upcoming',
  'meals',
  'food-log',
  // The member's own page, as a list of rows: a long label and a long link are
  // exactly what a 360dp phone has to hold.
  'account-owner',
  'account-claimed',
];

void main() {
  for (final String screen in _screens) {
    testWidgets('$screen fits a 360dp phone', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final List<String> problems = <String>[];
      final void Function(FlutterErrorDetails)? previous = FlutterError.onError;
      FlutterError.onError = (FlutterErrorDetails details) {
        problems.add(details.toString());
      };
      await tester.pumpWidget(previewApp(screen: screen));
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      FlutterError.onError = previous;
      while (tester.takeException() != null) {}
      expect(problems, isEmpty, reason: problems.join('\n---\n'));
    });
  }
}
