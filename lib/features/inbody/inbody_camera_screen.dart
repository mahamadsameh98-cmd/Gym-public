import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';

/// The camera we own, for photographing a printed report.
///
/// image_picker hands the job to the system camera app: it decides the zoom, it
/// decides the focus, and it hands back a file we cannot influence. This screen
/// keeps all of that: hardware zoom where the device has it, tap to focus with
/// a visible point, and a still at the highest resolution the camera offers.
///
/// It returns the path of the photo, and nothing else. Judging and reading it
/// happen after, in the screen that owns those.
class InBodyCameraScreen extends StatefulWidget {
  const InBodyCameraScreen({super.key, this.cameras});

  /// Injectable for tests: the app asks the platform, a test hands in a list.
  final List<CameraDescription>? cameras;

  @override
  State<InBodyCameraScreen> createState() => _InBodyCameraScreenState();
}

class _InBodyCameraScreenState extends State<InBodyCameraScreen> {
  CameraController? _controller;
  bool _ready = false;
  String _error = '';
  double _zoom = 1;
  double _maxZoom = 1;
  Offset? _focusAt;
  bool _focusing = false;
  bool _taking = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      final List<CameraDescription> cameras =
          widget.cameras ?? await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _error = 'مفيش كاميرا على الجهاز ده.');
        return;
      }
      final CameraDescription back = cameras.firstWhere(
        (CameraDescription c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      // ResolutionPreset.max: the still is the whole point. Everything after
      // this can only throw detail away, so nothing here should.
      final CameraController controller = CameraController(
        back,
        ResolutionPreset.max,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      // The device's real range, read from it rather than assumed: a slider
      // that offers 8x on a 3x camera is a slider that lies.
      double maxZoom = 1;
      try {
        maxZoom = await controller.getMaxZoomLevel();
      } catch (_) {
        // A camera that cannot report a range gets none, and the slider says so.
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _maxZoom = maxZoom;
        _ready = true;
      });
    } on CameraException catch (e) {
      setState(() => _error = e.code == 'CameraAccessDenied'
          ? 'التطبيق مش مسموح له يستخدم الكاميرا. اسمح له من إعدادات الموبايل.'
          : 'مقدرناش نفتح الكاميرا. جرّب تاني.');
    } catch (_) {
      setState(() => _error = 'مقدرناش نفتح الكاميرا. جرّب تاني.');
    }
  }

  Future<void> _setZoom(double level) async {
    final CameraController? controller = _controller;
    if (controller == null) {
      return;
    }
    final double clamped = CameraZoom.clamp(level, _maxZoom);
    setState(() => _zoom = clamped);
    try {
      await controller.setZoomLevel(clamped);
    } on CameraException {
      // A device that reports a zoom range and then refuses a value keeps the
      // picture it already has. Nothing is lost but the zoom.
    }
  }

  /// Tap to focus: the point the member touched becomes the point the camera
  /// focuses on, and a ring shows where that is until it settles.
  Future<void> _focus(Offset localPosition, Size size) async {
    final CameraController? controller = _controller;
    if (controller == null || size.width == 0 || size.height == 0) {
      return;
    }
    final double x = (localPosition.dx / size.width).clamp(0.0, 1.0);
    final double y = (localPosition.dy / size.height).clamp(0.0, 1.0);
    setState(() {
      _focusAt = localPosition;
      _focusing = true;
    });
    try {
      await controller.setFocusPoint(Offset(x, y));
      await controller.setFocusMode(FocusMode.locked);
      // Let the lens settle before the ring fades: a ring that disappears
      // instantly tells him nothing about whether it worked.
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await controller.setFocusMode(FocusMode.auto);
    } catch (_) {
      // Focus that is not supported is not an error worth his attention.
    }
    if (mounted) {
      setState(() {
        _focusing = false;
        _focusAt = null;
      });
    }
  }

  Future<void> _capture() async {
    final CameraController? controller = _controller;
    if (controller == null || _taking || !controller.value.isInitialized) {
      return;
    }
    // Never take the photo while the lens is visibly hunting: that is the shot
    // that comes back soft, and he would only find out after the read.
    if (_focusing) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    setState(() => _taking = true);
    try {
      final XFile shot = await controller.takePicture();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(shot.path);
    } catch (_) {
      if (mounted) {
        setState(() {
          _taking = false;
          _error = 'الصورة مش اتاخدت. جرّب تاني.';
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final CameraController? controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            if (_ready && controller != null)
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('inbody-camera-tap'),
                  onTapDown: (TapDownDetails d) => _focus(
                    d.localPosition,
                    MediaQuery.of(context).size,
                  ),
                  child: CameraPreview(controller),
                ),
              )
            else
              Positioned.fill(
                child: Center(
                  child: Text(
                    _error.isEmpty ? 'بنفتح الكاميرا…' : _error,
                    key: const Key('inbody-camera-status'),
                    textAlign: TextAlign.center,
                    style: AppText.body(t, size: 14).copyWith(color: Colors.white),
                  ),
                ),
              ),
            if (_focusAt != null)
              Positioned(
                left: _focusAt!.dx - 28,
                top: _focusAt!.dy - 28,
                child: IgnorePointer(
                  child: Container(
                    key: const Key('inbody-focus-ring'),
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: t.action, width: 2),
                    ),
                  ),
                ),
              ),
            if (_ready)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  color: Colors.black.withValues(alpha: 0.55),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'املأ الإطار بالورقة، ودوس على أي حتة تركّز عليها',
                        textAlign: TextAlign.center,
                        style: AppText.meta(t, size: 12.5)
                            .copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Text('تكبير',
                              style: AppText.meta(t, size: 12)
                                  .copyWith(color: Colors.white)),
                          Expanded(
                            child: Slider(
                              key: const Key('inbody-zoom'),
                              value: _zoom.clamp(1, _maxZoom == 0 ? 1 : _maxZoom),
                              min: 1,
                              max: _maxZoom <= 1 ? 1.0001 : _maxZoom,
                              onChanged: _maxZoom <= 1
                                  ? null
                                  : (double v) => _setZoom(v),
                            ),
                          ),
                        ],
                      ),
                      AppButton(
                        key: const Key('inbody-shutter'),
                        label: _taking ? 'بناخد الصورة…' : 'صوّر',
                        arrow: false,
                        busy: _taking,
                        onPressed: _taking ? null : _capture,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The zoom a device actually has.
///
/// A slider that offers 8x on a camera with 3x is a slider that lies, and a
/// slider that offers 1x on a camera with 8x hides the thing that makes small
/// print readable.
abstract final class CameraZoom {
  /// A device that reports no zoom range gets 1: no zoom, and the slider says
  /// so by being disabled rather than by pretending.
  static double clamp(double level, double max) {
    if (max <= 1) {
      return 1;
    }
    if (level < 1) {
      return 1;
    }
    return level > max ? max : level;
  }

  /// Whether this device can zoom at all.
  static bool available(double max) => max > 1;
}
