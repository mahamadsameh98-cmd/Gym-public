// Renders the InBody confirmation screen in the two states that matter: a
// partial read, where the reader's numbers are a head start, and no read at
// all, where the form is his to fill with the photo in front of him.

@Tags(<String>['shots'])
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_confirm_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/synthetic_sheet.dart';

const Key _shotKey = Key('shot');

/// A synthetic sheet: same layout as a real report, no member's data. The
/// owner's own photo is not a fixture and lives outside the repo.
Uint8List? _sheetPhoto() {
  final File f = File(kSyntheticSheetPng);
  if (!f.existsSync()) return null;
  return f.readAsBytesSync();
}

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
  // The face the app ships, so the render shows what the phone will show.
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
}

Future<void> _pump(WidgetTester tester, InBodyRead read) async {
  // Built and pumped inside runAsync: the fake clock never finishes decoding an
  // Image.memory, and a shot with a blank photo box would be a shot of the
  // harness.
  // Decode the photo before pumping: inside the fake clock an Image.memory
  // never finishes decoding and the shot shows a half-painted box instead of
  // the sheet.
  final Uint8List? bytes = _sheetPhoto();
  tester.view.physicalSize = const Size(1080, 1900);
  tester.view.devicePixelRatio = 2;
  await tester.runAsync(() async {
    await tester.pumpWidget(RepaintBoundary(
    key: _shotKey,
    child: TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(const NavyTokens()),
        // The app ships no flutter_localizations, so forcing an ar locale in
        // the harness leaves TextField with no MaterialLocalizations and the
        // shot fills with error boxes. RTL comes from Directionality, which is
        // what the product sets too.
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(540, 950)),
            child: InBodyConfirmScreen(
              api: MockApiClient(
                  latency: Duration.zero, inBodyStore: MemoryInBodyStore()),
              memberId: 'GR-1',
              read: read,
              photoBytes: bytes,
            ),
          ),
        ),
      ),
    ),
    ));
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await tester.pump();
  });
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('what the sheet says, pre-filled and marked',
      (WidgetTester tester) async {
    // The read comes from the sheet's own dump, so every number in a field is a
    // number the picture above it shows. A shot where the two disagree is a
    // claim we cannot stand behind.
    await _pump(tester, readSyntheticSheet());
    await _shoot(tester, 'confirm-partial');
  });

  testWidgets('no read at all: a blank form with the photo on it',
      (WidgetTester tester) async {
    await _pump(
      tester,
      const InBodyRead(values: <InBodyField, InBodyValue>{}),
    );
    await _shoot(tester, 'confirm-nothing');
  });
}
