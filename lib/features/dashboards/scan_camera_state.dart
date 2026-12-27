// What the scan sheet is doing, decided from facts rather than guessed at in
// the widget.
//
// The sheet is the one screen that can look broken while every part of it is
// working: a camera the phone has refused shows nothing, a barcode reader whose
// model is still downloading shows nothing, and a code that is simply not in
// the frame shows nothing. The three need different sentences. A man at a desk
// must never be told to "try again" for a permission only he can grant, and a
// running camera must never be told the reader is still getting ready.
//
// The decision is a pure function so its wording can be tested without a
// camera, which is the part a test can actually hold.

import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Why the camera is not producing frames, as far as the phone will say.
enum CameraTrouble { none, permissionDenied, unsupported, other }

CameraTrouble cameraTroubleOf(Object? error) {
  if (error == null) {
    return CameraTrouble.none;
  }
  if (error is MobileScannerException) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return CameraTrouble.permissionDenied;
      case MobileScannerErrorCode.unsupported:
        return CameraTrouble.unsupported;
      default:
        return CameraTrouble.other;
    }
  }
  return CameraTrouble.other;
}

/// How long a running camera gets before the sheet stops being quiet and starts
/// telling the man what to do with his hands.
const Duration kScanHintAfter = Duration(seconds: 8);

/// How long the camera itself gets to come up. This is about the camera, never
/// about the barcode model: a camera that is running with a model that is still
/// downloading keeps scanning, because the model arrives on its own and the man
/// is already standing there.
const Duration kScanCameraStartupLimit = Duration(seconds: 25);

/// What the sheet shows right now.
class ScanCameraView {
  const ScanCameraView({
    this.title,
    this.body,
    this.hint,
    this.showSettings = false,
    this.showRetry = false,
  });

  /// The trouble's heading. Null when there is no trouble to report.
  final String? title;
  final String? body;

  /// A quiet line under a working camera.
  final String? hint;

  final bool showSettings;
  final bool showRetry;

  bool get hasTrouble => title != null;
}

ScanCameraView scanCameraView({
  required Object? error,
  required bool hintShown,
}) {
  switch (cameraTroubleOf(error)) {
    case CameraTrouble.permissionDenied:
      return const ScanCameraView(
        title: 'الكاميرا مقفولة للتطبيق',
        body: 'التطبيق مش مسموح له يستخدم الكاميرا، فالقراية مش هتشتغل من هنا. '
            'افتح إعدادات الموبايل، واسمح بالكاميرا، وارجع.',
        showSettings: true,
      );
    case CameraTrouble.unsupported:
      return const ScanCameraView(
        title: 'الكاميرا مش متاحة',
        body: 'الموبايل ده مش بيدعم قراية الأكواد بالكاميرا.',
      );
    case CameraTrouble.other:
      return const ScanCameraView(
        title: 'الكاميرا ماشتغلتش',
        body: 'جرّب تشغّلها تاني. لو نفس الحكاية، اقفل التطبيق وافتحه من جديد.',
        showRetry: true,
      );
    case CameraTrouble.none:
      break;
  }
  return ScanCameraView(
    hint: hintShown
        ? 'الكاميرا شغالة ومفيش قراية لسه. قرّب الكود جوه الإطار، '
            'وشغّل الكشاف لو المكان ضلمة.'
        : null,
  );
}

const MethodChannel _settingsChannel = MethodChannel('gymreach/app_settings');

/// Opens this app's own page in the phone's settings, where the camera
/// permission lives. Android stops asking once the permission is refused for
/// good, so this page is the only way back; false means the phone did not take
/// it and the screen has to say the path by hand.
Future<bool> openAppSettingsPage() async {
  try {
    final bool? opened = await _settingsChannel.invokeMethod<bool>('open');
    return opened ?? false;
  } catch (_) {
    return false;
  }
}
