// What the scan sheet says, decided without a camera.
//
// The sheet is the one screen that can look broken while every part of it is
// working, so its sentences are the fix: a denied camera must not be told to
// "try again", a running camera must not be told the reader is still getting
// ready, and nothing here may blame the member's code.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/dashboards/scan_camera_state.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  test('a running camera with no trouble is quiet at first', () {
    final ScanCameraView view =
        scanCameraView(error: null, hintShown: false);
    expect(view.hasTrouble, isFalse);
    expect(view.hint, isNull);
  });

  test('a running camera that has not read anything says what to do', () {
    final ScanCameraView view = scanCameraView(error: null, hintShown: true);
    expect(view.hasTrouble, isFalse);
    expect(view.hint, contains('مفيش قراية لسه'));
    // Not «مفيش تطابق»: a camera that has not read yet is not a verdict on the
    // member's code.
    expect(view.hint, isNot(contains('مفيش تطابق')));
  });

  test('a denied camera offers the settings page, never a retry', () {
    final ScanCameraView view = scanCameraView(
      error: const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      ),
      hintShown: true,
    );
    expect(view.hasTrouble, isTrue);
    expect(view.title, 'الكاميرا مقفولة للتطبيق');
    expect(view.showSettings, isTrue);
    // Android stops asking once it is refused for good, so a retry button here
    // would be a button that can never work.
    expect(view.showRetry, isFalse);
  });

  test('a camera that failed offers a retry', () {
    final ScanCameraView view = scanCameraView(
      error: const MobileScannerException(
        errorCode: MobileScannerErrorCode.genericError,
      ),
      hintShown: false,
    );
    expect(view.title, 'الكاميرا ماشتغلتش');
    expect(view.showRetry, isTrue);
    expect(view.showSettings, isFalse);
  });

  test('an unsupported phone says so instead of pretending', () {
    final ScanCameraView view = scanCameraView(
      error: const MobileScannerException(
        errorCode: MobileScannerErrorCode.unsupported,
      ),
      hintShown: false,
    );
    expect(view.title, 'الكاميرا مش متاحة');
    expect(view.showRetry, isFalse);
    expect(view.showSettings, isFalse);
  });

  test('the trouble is read off the reader code, not off the message text', () {
    expect(
      cameraTroubleOf(const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      )),
      CameraTrouble.permissionDenied,
    );
    expect(cameraTroubleOf(StateError('something else')), CameraTrouble.other);
    expect(cameraTroubleOf(null), CameraTrouble.none);
  });
}
