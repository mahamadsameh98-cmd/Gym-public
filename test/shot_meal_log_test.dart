// Renders the day's log with a search typed and two rows already logged.

@Tags(<String>['shots'])
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/food/food_catalog.dart';
import 'package:gym_reach/features/food/food_exclusions.dart';
import 'package:gym_reach/features/food/meal_log.dart';
import 'package:gym_reach/features/food/meal_log_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

final String _fixture = r'''{"version": 1, "builtFrom": "test", "license": "test", "items": [{"id": "eg-001", "name": "كشري", "synonyms": ["كشري مصري"], "category": "dish", "categoryName": "أطباق مصرية", "per100": {"kcal": 133.62, "protein": 4.2, "fat": 3.16, "carb": 22.29, "fiber": 1.92}, "measures": [{"label": "طبق وسط", "grams": 350}, {"label": "طبق كبير", "grams": 500}], "source": {"kind": "computed", "id": "recipe-001", "credit": "محسوب من مكوناته", "recipe": [{"fdcId": "168879", "grams": 60, "cookedGrams": 168.0, "name": "Rice, white, medium-grain, raw, enriched"}]}}, {"id": "eg-002", "name": "فول مدمس", "synonyms": ["فول", "فول بالزيت"], "category": "legume", "categoryName": "بقوليات", "per100": {"kcal": 110, "protein": 7.6, "fat": 0.4, "carb": 19.6, "fiber": 5.4}, "measures": [{"label": "طبق صغير", "grams": 170}], "source": {"kind": "usda_sr_legacy", "id": "173757", "credit": "USDA"}}, {"id": "eg-003", "name": "طعمية", "synonyms": ["فلافل"], "category": "dish", "categoryName": "أطباق مصرية", "per100": {"kcal": 333, "protein": 13.3, "fat": 17.8, "carb": 31.8, "fiber": 4.9}, "measures": [{"label": "قرص", "grams": 30}], "source": {"kind": "usda_sr_legacy", "id": "174272", "credit": "USDA"}}, {"id": "eg-004", "name": "فول مدمس بالزيت", "synonyms": ["فول بالزيت الحار"], "category": "dish", "categoryName": "أطباق مصرية", "per100": {"kcal": 158, "protein": 7.0, "fat": 8.1, "carb": 15.6, "fiber": 4.4}, "measures": [{"label": "طبق وسط", "grams": 250}], "source": {"kind": "computed", "id": "recipe-004", "credit": "محسوب", "recipe": [{"fdcId": "1", "grams": 170, "cookedGrams": 170, "name": "Fava beans"}]}}, {"id": "eg-005", "name": "عيش بلدي", "synonyms": ["عيش", "خبز بلدي"], "category": "grain", "categoryName": "حبوب وخبز", "per100": {"kcal": 265, "protein": 8.9, "fat": 1.2, "carb": 55, "fiber": 2.3}, "measures": [{"label": "رغيف", "grams": 90}], "source": {"kind": "usda_sr_legacy", "id": "18060", "credit": "USDA"}}, {"id": "eg-006", "name": "زبادي كامل الدسم", "synonyms": ["روب", "لبن رايب"], "category": "dairy", "categoryName": "ألبان وبيض", "per100": {"kcal": 61, "protein": 3.5, "fat": 3.3, "carb": 4.7, "fiber": 0}, "measures": [{"label": "علبة", "grams": 170}], "source": {"kind": "usda_sr_legacy", "id": "170886", "credit": "USDA"}}, {"id": "eg-007", "name": "طماطم", "synonyms": ["بندورة"], "category": "vegetable", "categoryName": "خضار", "per100": {"kcal": 18, "protein": 0.9, "fat": 0.2, "carb": 3.9, "fiber": 1.2}, "measures": [{"label": "حبة وسط", "grams": 123}], "source": {"kind": "usda_sr_legacy", "id": "170457", "credit": "USDA"}}]}''';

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

  testWidgets('meal log with a search and two rows', (WidgetTester tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final MemoryMealLogStore store = MemoryMealLogStore();
    await store.add('m1', MealLogEntry(
      id: 'a', foodId: 'eg-001', grams: 170, at: DateTime.now()));
    await store.add('m1', MealLogEntry(
      id: 'b', foodId: 'eg-003', grams: 30, at: DateTime.now()));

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
          home: MealLogScreen(
            memberId: 'm1',
            catalog: Future<FoodCatalog>.value(FoodCatalog.parse(_fixture)),
            exclusions: MemoryFoodExclusionStore(),
            store: store,
          ),
        ),
      ),
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.enterText(find.byType(TextField).first, 'فول');
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    final RenderRepaintBoundary boundary =
        tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    final File out = File('/downloads/shots/meal-log-2x.png');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('wrote ${out.path} ${image.width}x${image.height}');
  });
}
