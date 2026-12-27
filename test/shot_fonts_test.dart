// Three Arabic faces on the same sentence, so the choice is looked at rather
// than argued about.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

const Key _shotKey = Key('shot');

Future<void> _load(String family, List<String> paths) async {
  final FontLoader loader = FontLoader(family);
  for (final String p in paths) {
    final File f = File(p);
    if (f.existsSync()) {
      loader.addFont(
          Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    }
  }
  await loader.load();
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

  final FontLoader icons = FontLoader('MaterialIcons');
  final File iconFont = File(
      '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFont.existsSync()) {
    icons.addFont(
        Future<ByteData>.value(ByteData.sublistView(iconFont.readAsBytesSync())));
    await icons.load();
  }

  const String cache =
      '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts';
  await _load('Roboto', <String>['$cache/Roboto-Regular.ttf']);
  const String noto = '/usr/share/fonts/truetype/noto';
  await _load('Noto Sans Arabic', <String>['$noto/NotoSansArabic-Regular.ttf']);
  await _load('Noto Kufi Arabic', <String>['$noto/NotoKufiArabic-Regular.ttf']);
  await _load('Noto Naskh Arabic', <String>['$noto/NotoNaskhArabic-Regular.ttf']);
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
  image.dispose();
}

Widget _sample(AppTokens t, String family) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(family,
            textDirection: TextDirection.ltr,
            style: AppText.meta(t, size: 12)),
        const SizedBox(height: 6),
        Text(
          'تحليل الجسم',
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: family,
            fontFamilyFallback: <String>[family],
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: t.text,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'القراءات بين 85.2 و 88.4، وعددها 3.',
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: family,
            fontFamilyFallback: <String>[family],
            fontSize: 14,
            color: t.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'الجيم بيمسح كود الكارت اللي فوق عند الباب، والحضور بيتسجل بعد ما تأكد '
          'على تليفونك.',
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: family,
            fontFamilyFallback: <String>[family],
            fontSize: 13,
            color: t.textMuted,
          ),
        ),
      ],
    ),
  );
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('four faces on the same copy', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1800);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(RepaintBoundary(
      key: _shotKey,
      child: TokensScope(
        tokens: const NavyTokens(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(const NavyTokens()),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Builder(
            builder: (BuildContext context) {
              final AppTokens t = TokensScope.of(context);
              return Container(
                color: t.background,
                child: Column(
                  children: <Widget>[
                    for (final String family in <String>[
                      'Roboto',
                      'Noto Sans Arabic',
                      'Noto Kufi Arabic',
                      'Noto Naskh Arabic',
                    ])
                      _sample(t, family),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await _shoot(tester, 'font-candidates');
  });
}
