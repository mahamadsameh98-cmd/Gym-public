// Renders the plan screen for a member with recorded conditions, so the
// blocked state and its wording can be looked at.

@Tags(<String>['shots'])
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/food/food_catalog.dart';
import 'package:gym_reach/features/food/food_exclusions.dart';
import 'package:gym_reach/features/food/meal_plan_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

const String _fixture = '''
{"version":1,"builtFrom":"test","license":"test","items":[
{"id":"eg-001","name":"فول مدمس","synonyms":["فول"],"category":"legume","categoryName":"بقوليات",
 "per100":{"kcal":110,"protein":7.6,"fat":0.4,"carb":19.6,"fiber":5.4},
 "measures":[{"label":"طبق صغير","grams":170}],
 "source":{"kind":"usda_sr_legacy","id":"173757","credit":"USDA"}},
{"id":"eg-003","name":"كشري","synonyms":["كشري مصري"],"category":"dish","categoryName":"أطباق مصرية",
 "per100":{"kcal":133.6,"protein":4.2,"fat":3.2,"carb":22.3,"fiber":1.9},
 "measures":[{"label":"طبق وسط","grams":350}],
 "source":{"kind":"computed","id":"recipe-1","credit":"محسوب",
   "recipe":[{"fdcId":"168879","grams":60,"cookedGrams":168,"name":"Rice"}]}}
]}
''';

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
  final String flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/tmp/sdk/flutter';
  final File iconFont = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFont.existsSync()) {
    final FontLoader icons = FontLoader('MaterialIcons');
    icons.addFont(
        Future<ByteData>.value(ByteData.sublistView(iconFont.readAsBytesSync())));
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('plan blocked by a recorded condition', (WidgetTester tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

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
          home: MealPlanScreen(
            catalog: Future<FoodCatalog>.value(FoodCatalog.parse(_fixture)),
            exclusions: MemoryFoodExclusionStore(),
            api: MockApiClient(latency: Duration.zero),
            conditions: Future<List<String>>.value(
              const <String>['سكر', 'ضغط', 'مشاكل في الكلى'],
            ),
          ),
        ),
      ),
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    final RenderRepaintBoundary boundary =
        tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    final File out = File('/downloads/shots/plan-blocked-2x.png');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('wrote ${out.path} ${image.width}x${image.height}');
  });
}
