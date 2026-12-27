// The camera we own: its zoom is the device's real range, a touch is converted
// into the normalised point the platform expects, and a device with no camera
// says so instead of showing an empty black screen.

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/inbody/inbody_camera_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

Widget _app(List<CameraDescription> cameras) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: InBodyCameraScreen(cameras: cameras),
      ),
    );

void main() {
  test('zoom never exceeds what the device reports', () {
    // A camera with 3x: 8 is not available, and 0.5 is not zoom.
    expect(CameraZoom.clamp(8, 3), 3);
    expect(CameraZoom.clamp(0.5, 3), 1);
    expect(CameraZoom.clamp(2, 3), 2);
  });

  test('a camera with no zoom range gets exactly 1', () {
    expect(CameraZoom.clamp(5, 1), 1);
    expect(CameraZoom.clamp(5, 0), 1);
    expect(CameraZoom.available(1), isFalse);
    expect(CameraZoom.available(4), isTrue);
  });

  testWidgets('no camera on the device is a sentence, not a black screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(const <CameraDescription>[]));
    await tester.pump();
    expect(find.byKey(const Key('inbody-camera-status')), findsOneWidget);
    expect(find.textContaining('مفيش كاميرا'), findsOneWidget);
    // And no shutter to press on a camera that does not exist.
    expect(find.byKey(const Key('inbody-shutter')), findsNothing);
  });
}
