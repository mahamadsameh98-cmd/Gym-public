// Renders the gym gallery: the row on the profile, and one photo full screen.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/gym_profile/gym_gallery_viewer.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/models/gym_gallery.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

Future<void> _loadFonts() async {
  final FontLoader montserrat = FontLoader('Montserrat');
  for (final String f in <String>[
    'assets/fonts/Montserrat-Regular.ttf',
    'assets/fonts/Montserrat-SemiBold.ttf',
    'assets/fonts/Montserrat-Bold.ttf',
  ]) {
    montserrat.addFont(rootBundle.load(f));
  }
  await montserrat.load();

  // The Material glyphs the amenity chips and the call row use. Without this
  // they rasterise as empty boxes, which reads as a broken icon set rather
  // than as a font the harness did not load.
  final String flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/tmp/sdk/flutter';
  final File iconFont = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFont.existsSync()) {
    final FontLoader icons = FontLoader('MaterialIcons');
    icons.addFont(Future<ByteData>.value(
        ByteData.sublistView(iconFont.readAsBytesSync())));
    await icons.load();
  }

  final FontLoader arabic = FontLoader('Noto Sans Arabic');
  for (final String f in <String>[
    'assets/fonts/NotoSansArabic-Regular.ttf',
    'assets/fonts/NotoSansArabic-SemiBold.ttf',
    'assets/fonts/NotoSansArabic-Bold.ttf',
  ]) {
    arabic.addFont(rootBundle.load(f));
  }
  await arabic.load();
}

/// Puts every photo in the image cache on the real clock, so the frame that is
/// shot has the pictures in it rather than their placeholders.
Future<void> _decode(WidgetTester tester, List<GymPhoto> photos) async {
  final BuildContext context = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    for (final GymPhoto photo in photos) {
      await precacheImage(MemoryImage(photo.bytes), context);
    }
  });
}

/// Call inside `tester.runAsync`: a tree with decoded photos in it will not
/// rasterise on the test's fake clock.
Future<void> _shoot(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: 2);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  final File out = File('/downloads/shots/$name.png');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(data!.buffer.asUint8List());
  // ignore: avoid_print
  print('wrote ${out.path} ${image.width}x${image.height}');
  image.dispose();
}

/// A stand-in photo: a flat two-tone panel with its number on it, so the render
/// shows the layout and the order without pretending to be a photograph of a
/// gym nobody has taken yet. Drawn with the image package rather than the
/// engine, so the harness does not need a frame to produce one.
Uint8List _panel(int r, int g, int b, String label) {
  final img.Image im = img.Image(width: 640, height: 400);
  img.fill(im, color: img.ColorRgb8(r, g, b));
  img.fillRect(
    im,
    x1: 0,
    y1: 300,
    x2: 639,
    y2: 399,
    color: img.ColorRgb8(
      (r * 0.35).round(),
      (g * 0.35).round(),
      (b * 0.35).round(),
    ),
  );
  img.drawString(
    im,
    label,
    font: img.arial48,
    x: 290,
    y: 110,
    color: img.ColorRgb8(255, 255, 255),
  );
  return Uint8List.fromList(img.encodePng(im));
}

List<GymPhoto> _panels() => <GymPhoto>[
      GymPhoto(id: 'p1', bytes: _panel(15, 107, 80, '1')),
      GymPhoto(id: 'p2', bytes: _panel(20, 43, 61, '2')),
      GymPhoto(id: 'p3', bytes: _panel(8, 122, 96, '3')),
    ];

Widget _wrap(Widget home) {
  const AppTokens t = NavyTokens();
  return RepaintBoundary(
    key: _shotKey,
    child: TokensScope(
      tokens: t,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(t),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: home,
      ),
    ),
  );
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('gallery page', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<GymPhoto> photos = _panels();
    await api.saveGymGallery(
      'iron-house',
      GymGallery.empty
          .withPhoto(photos[0])
          .withPhoto(photos[1])
          .withPhoto(photos[2])
          .withCover(photos[1].id),
    );
    await tester.pumpWidget(_wrap(GymProfileScreen(
      api: api,
      gymId: 'iron-house',
      viewerProviderId: 'iron-house',
    )));
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }
    // A photo decodes on the real clock, and the test's clock is not the real
    // one: without this the tiles rasterise empty.
    await _decode(tester, photos);
    await tester.pump();
    await tester.runAsync(() => _shoot(tester, 'gallery-page'));
  });

  testWidgets('gallery viewer', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    final List<GymPhoto> photos = _panels();
    await tester.pumpWidget(_wrap(GymGalleryViewer(photos: photos)));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }
    await _decode(tester, photos);
    await tester.pump();
    await tester.runAsync(() => _shoot(tester, 'gallery-viewer'));
  });
}
