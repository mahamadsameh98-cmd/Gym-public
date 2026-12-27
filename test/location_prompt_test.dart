// A location button that says which step failed.
//
// The complaint: asking the app for his area never asked the phone for
// permission. The order of the checks changed (permission first, then the
// service), and when nothing comes back the screen now says why instead of one
// vague sentence.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/location/device_location.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_application_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A phone that refuses the permission for good, the way Android does after two
/// refusals: the app cannot show a prompt any more, and only the settings
/// screen can change it.
class _RefusedForever implements DeviceLocation {
  @override
  LocationProblem? get lastProblem => LocationProblem.refusedForever;

  @override
  Future<({double lat, double lng})?> currentFix() async => null;
}

/// A phone with its location service switched off, permission granted.
class _ServiceOff implements DeviceLocation {
  @override
  LocationProblem? get lastProblem => LocationProblem.serviceOff;

  @override
  Future<({double lat, double lng})?> currentFix() async => null;
}

Future<void> _press(WidgetTester tester, DeviceLocation device) async {
  tester.view.physicalSize = const Size(400, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final MockApiClient api =
      MockApiClient(latency: Duration.zero, deviceLocation: device);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: ProviderApplicationScreen(api: api),
    ),
  ));
  await tester.pump();
  // The pin belongs to a place, so it is asked for on the gym's kind only.
  await tester.tap(find.byKey(const Key('apply-kind-gym')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('استخدم موقعي الحالي'));
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a permission refused for good points at the phone settings',
      (WidgetTester tester) async {
    await _press(tester, _RefusedForever());
    expect(find.textContaining('إعدادات الموبايل'), findsOneWidget);
  });

  testWidgets('a location service that is off says so, and does not blame him',
      (WidgetTester tester) async {
    await _press(tester, _ServiceOff());
    expect(find.textContaining('خدمة الموقع في الموبايل مقفولة'), findsOneWidget);
  });
}
