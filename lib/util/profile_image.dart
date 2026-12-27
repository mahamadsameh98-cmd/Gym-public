import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';
import '../widgets/app_button.dart';

/// Asks the member where the photo comes from, then returns it ready to store.
///
/// The result is a square, centre-cropped, downscaled image: the avatar draws
/// it inside a circle, so a square is all the crop that is needed and the
/// stored bytes stay small. Returns null when the member backs out, and throws
/// [PhotoCancelled] when they ask to remove the current photo.
Future<Uint8List?> pickProfilePhoto(BuildContext context) async {
  final AppTokens t = TokensScope.of(context);
  final ImageSource? source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: t.elevated,
    showDragHandle: true,
    builder: (BuildContext sheetContext) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.xl,
          0,
          AppSpace.xl,
          AppSpace.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('صورة الحساب', style: AppText.h2(t, size: 18)),
            const SizedBox(height: 4),
            Text(
              'بتتقطع مربعة وبعدين بتتعرض في دايرة. بتتخزن على الجهاز لحد ما يبقى فيه سيرفر.',
              style: AppText.caption(t),
            ),
            const SizedBox(height: AppSpace.lg),
            AppButton(
              label: 'من المعرض',
              leading: GymIcons.addPhoto,
              arrow: false,
              onPressed: () =>
                  Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
            if (!kIsWeb) ...<Widget>[
              const SizedBox(height: AppSpace.md),
              AppButton(
                label: 'التقاط صورة',
                tone: AppButtonTone.outline,
                leading: GymIcons.addPhoto,
                arrow: false,
                onPressed: () =>
                    Navigator.of(sheetContext).pop(ImageSource.camera),
              ),
            ],
          ],
        ),
      );
    },
  );
  if (source == null) {
    return null;
  }
  final XFile? picked = await ImagePicker().pickImage(
    source: source,
    maxWidth: 2048,
    maxHeight: 2048,
    imageQuality: 90,
  );
  if (picked == null) {
    return null;
  }
  final Uint8List raw = await picked.readAsBytes();
  return squareCrop(raw, size: 512);
}

/// Centre-crops [raw] to a square and scales it to [size], encoded as PNG.
Future<Uint8List?> squareCrop(Uint8List raw, {int size = 512}) async {
  final ui.Codec codec = await ui.instantiateImageCodec(raw);
  final ui.FrameInfo frame = await codec.getNextFrame();
  final ui.Image image = frame.image;
  final double side = image.width < image.height
      ? image.width.toDouble()
      : image.height.toDouble();
  final ui.Rect src = ui.Rect.fromCenter(
    center: Offset(image.width / 2, image.height / 2),
    width: side,
    height: side,
  );
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  final ui.Rect dst = ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble());
  canvas.drawImageRect(
      image, src, dst, Paint()..filterQuality = FilterQuality.high);
  final ui.Image cropped = await recorder.endRecording().toImage(size, size);
  final ByteData? data = await cropped.toByteData(
    format: ui.ImageByteFormat.png,
  );
  image.dispose();
  cropped.dispose();
  return data?.buffer.asUint8List();
}
