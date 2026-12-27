import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';
import '../widgets/app_button.dart';

/// Asks where the photos come from, then hands back the raw bytes of what was
/// picked. Empty when the gym backs out.
///
/// Several at once from the gallery, one from the camera: the system camera
/// hands back a single frame, so offering "camera" inside a multi-pick would be
/// a promise the picker cannot keep.
Future<List<Uint8List>> pickGalleryPhotos(BuildContext context) async {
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
            Text('صور الجيم', style: AppText.h2(t, size: 18)),
            const SizedBox(height: 4),
            Text(
              'بتتخزن على الجهاز لحد ما يبقى فيه سيرفر. أول صورة بتتحط بتتقترح كغلاف، وتقدر تغيّرها.',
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
    return const <Uint8List>[];
  }
  final ImagePicker picker = ImagePicker();
  if (source == ImageSource.camera) {
    final XFile? shot = await picker.pickImage(source: ImageSource.camera);
    if (shot == null) {
      return const <Uint8List>[];
    }
    return <Uint8List>[await shot.readAsBytes()];
  }
  final List<XFile> picked = await picker.pickMultiImage();
  final List<Uint8List> out = <Uint8List>[];
  for (final XFile file in picked) {
    out.add(await file.readAsBytes());
  }
  return out;
}

/// The bytes a gallery stores: the photo scaled down to [maxSide] on its long
/// edge and encoded as JPEG.
///
/// A gallery photo is looked at full screen on a phone, so 1600 is past what a
/// phone can show and small enough that a gallery of ten stays a couple of
/// megabytes on the device. Decoding is skipped when the picture is already
/// small enough and already a JPEG.
Future<Uint8List> prepareGalleryPhoto(
  Uint8List raw, {
  int maxSide = 1600,
  int quality = 82,
}) async {
  final img.Image? decoded = img.decodeImage(raw);
  if (decoded == null) {
    // Not something the image package can read: stored as it came rather than
    // dropped, so a format the phone's own encoder produces still lands.
    return raw;
  }
  final int longEdge =
      decoded.width > decoded.height ? decoded.width : decoded.height;
  img.Image out = decoded;
  if (longEdge > maxSide) {
    final double scale = maxSide / longEdge;
    out = img.copyResize(
      decoded,
      width: (decoded.width * scale).round(),
      height: (decoded.height * scale).round(),
      interpolation: img.Interpolation.average,
    );
  }
  return Uint8List.fromList(img.encodeJpg(out, quality: quality));
}

/// An id for a photo the gym just added. Unique on the device, which is all the
/// id has to be until the server hands out its own.
String newPhotoId([Random? random]) {
  final Random r = random ?? Random();
  final int stamp = DateTime.now().microsecondsSinceEpoch;
  final int salt = r.nextInt(1 << 20);
  return 'gp-$stamp-$salt';
}

/// One photo, from the camera or the gallery, saved where it will still be
/// there tomorrow.
///
/// The machine screens used to open the gallery straight away, which is the one
/// answer to a question the member never got asked, and the file they handed
/// back lived in the app's cache: the photo showed on the sheet and was gone
/// after a restart. So this asks first, then copies what was picked into the
/// app's own folder and returns that path.
Future<String?> pickOnePhotoPath(BuildContext context) async {
  final AppTokens t = TokensScope.of(context);
  final ImageSource? source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: t.elevated,
    showDragHandle: true,
    builder: (BuildContext sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.xl, 0, AppSpace.xl, AppSpace.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('صورة الجهاز', style: AppText.h2(t, size: 18)),
          const SizedBox(height: 4),
          Text('صوّره دلوقتي، أو اختار صورة من الموبايل.',
              style: AppText.caption(t)),
          const SizedBox(height: AppSpace.lg),
          if (!kIsWeb)
            AppButton(
              key: const Key('photo-from-camera'),
              label: 'التقاط صورة',
              leading: GymIcons.addPhoto,
              arrow: false,
              onPressed: () =>
                  Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
          const SizedBox(height: AppSpace.md),
          AppButton(
            key: const Key('photo-from-gallery'),
            label: 'من المعرض',
            tone: AppButtonTone.outline,
            leading: GymIcons.addPhoto,
            arrow: false,
            onPressed: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) {
    return null;
  }
  final XFile? picked = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    imageQuality: 85,
  );
  if (picked == null) {
    return null;
  }
  return keepPhoto(picked.path);
}

/// Copies a picked file into the app's own folder and returns the new path.
///
/// A picked file lives in the cache, and the cache is the system's to empty.
/// The record keeps a path, so the path has to point at a file the app owns.
Future<String?> keepPhoto(String path) async {
  try {
    final Directory dir = Directory(
        '${(await getApplicationDocumentsDirectory()).path}/photos');
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final String name = '${DateTime.now().microsecondsSinceEpoch}'
        '${path.substring(path.lastIndexOf('.'))}';
    final File copy = await File(path).copy('${dir.path}/$name');
    return copy.path;
  } on Object {
    // No folder to write to: the picked path is still better than nothing.
    return path;
  }
}
