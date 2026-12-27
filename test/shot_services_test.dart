// Renders the coach's services screen so the result can be looked at: the
// empty state, the list, and the sheet with a refusal in it.

@Tags(<String>['shots'])
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/coach_services_store.dart';
import 'package:gym_reach/features/dashboards/provider_services_screen.dart';
import 'package:gym_reach/models/coach_session.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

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

  final FontLoader icons = FontLoader('MaterialIcons');
  final File iconFont = File(
      '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFont.existsSync()) {
    icons.addFont(
        Future<ByteData>.value(ByteData.sublistView(iconFont.readAsBytesSync())));
    await icons.load();
  }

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

Future<void> _pump(WidgetTester tester, CoachServicesStore store,
    {double height = 900, double width = 540}) async {
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  await tester.pumpWidget(RepaintBoundary(
    key: _shotKey,
    child: TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        // Right to left in the app's builder, which wraps the navigator: a
        // Directionality inside `home` does not reach a bottom sheet, and a
        // Directionality above MaterialApp is overridden by it. The builder is
        // the one place that covers every route, which is what the real app
        // does in app.dart.
        builder: (BuildContext _, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        theme: buildAppTheme(const NavyTokens()),
        // No locale override: the test tree has no Arabic material
        // localizations, and a bottom sheet needs them. The screen is Arabic
        // copy in a right-to-left Directionality, which is what is being
        // looked at.
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, height)),
          child: ProviderServicesScreen(
            providerId: 'c-ahmed',
            store: store,
          ),
        ),
      ),
    ),
  ));
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('a coach who has written nothing', (WidgetTester tester) async {
    await _pump(tester, MemoryCoachServicesStore());
    await _shoot(tester, 'services-empty');
  });

  testWidgets('two services he wrote', (WidgetTester tester) async {
    final MemoryCoachServicesStore store = MemoryCoachServicesStore();
    await store.save('c-ahmed', <CoachSessionOffer>[
      const CoachSessionOffer(
        id: 's1',
        kind: SessionKind.single,
        title: 'حصة فردية',
        sessions: 1,
        price: 350,
      ),
      const CoachSessionOffer(
        id: 's2',
        kind: SessionKind.pack,
        title: 'باقة ٨ حصص',
        sessions: 8,
        price: 1200,
        durationDays: 30,
      ),
    ]);
    await _pump(tester, store);
    await _shoot(tester, 'services-list');
  });

  testWidgets('the sheet refusing a package with no period',
      (WidgetTester tester) async {
    final MemoryCoachServicesStore store = MemoryCoachServicesStore();
    await _pump(tester, store, height: 900);
    await tester.tap(find.byKey(const Key('service-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('service-title')), 'باقة');
    await tester.enterText(find.byKey(const Key('service-price')), '1200');
    await tester.tap(find.byKey(const Key('service-kind-pack')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('service-save')));
    await tester.pumpAndSettle();
    await _shoot(tester, 'services-refusal');
  });
}
