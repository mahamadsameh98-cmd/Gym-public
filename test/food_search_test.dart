import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/food/food_item.dart';
import 'package:gym_reach/features/food/food_search.dart';

FoodItem _item(String id, String name, List<String> synonyms,
        {String nameEn = ''}) =>
    FoodItem(
      id: id,
      name: name,
      nameEn: nameEn,
      synonyms: synonyms,
      category: 'dish',
      categoryName: 'أطباق مصرية',
      per100: const FoodMacros(
        kcal: 130,
        protein: 4,
        fat: 3,
        carb: 22,
        fiber: 2,
      ),
      measures: const <FoodMeasure>[FoodMeasure(label: 'طبق', grams: 350)],
      computed: true,
      sourceId: 'recipe-1',
      credit: 'محسوب',
      recipe: const <RecipeLine>[],
      searchName: normalizeFoodText(name),
      searchSynonyms: normalizeFoodText(synonyms.join(' ')),
      searchNameEn: normalizeFoodText(nameEn),
    );

void main() {
  group('normalizeFoodText', () {
    test('folds the alef forms to one letter', () {
      expect(normalizeFoodText('أرز'), 'ارز');
      expect(normalizeFoodText('إضافة'), 'اضافه');
      expect(normalizeFoodText('آيس كريم'), 'ايس كريم');
    });

    test('folds alef maqsura and ta marbuta', () {
      expect(normalizeFoodText('كشرى'), 'كشري');
      expect(normalizeFoodText('سلطة'), 'سلطه');
    });

    test('drops diacritics and tatweel', () {
      expect(normalizeFoodText('معلّقة'), 'معلقه');
      expect(normalizeFoodText('كـــشري'), 'كشري');
    });

    test('writes Arabic-Indic digits as Latin, as the rest of the app does', () {
      expect(normalizeFoodText('١٢٣'), '123');
      expect(normalizeFoodText('۲ کوب'), '2 کوب'.replaceAll('۲', '2'));
      expect(normalizeFoodText('٣ كوب لبن'), '3 كوب لبن');
    });

    test('collapses spaces', () {
      expect(normalizeFoodText('  فول   مدمس  '), 'فول مدمس');
    });
  });

  group('searchFoods', () {
    final List<FoodItem> table = <FoodItem>[
      _item('eg-1', 'كشري', <String>['كشري مصري'], nameEn: 'Koshary'),
      _item('eg-5', 'صدور فراخ', <String>['فراخ'],
          nameEn: 'Chicken, broilers or fryers, breast, raw'),
      _item('eg-2', 'ملوخية', <String>['ملوخيه بالفراخ']),
      _item('eg-3', 'فول مدمس', <String>['فول']),
      _item('eg-4', 'طعمية', <String>['فلافل']),
    ];

    test('finds a dish typed with a different alef maqsura', () {
      final List<FoodHit> hits = searchFoods(table, 'كشرى');
      expect(hits.first.item.name, 'كشري');
    });

    test('finds a dish by its Egyptian name', () {
      final List<FoodHit> hits = searchFoods(table, 'فلافل');
      expect(hits.single.item.name, 'طعمية');
    });

    test('an exact name comes before a longer name containing it', () {
      final List<FoodHit> hits = searchFoods(table, 'فول');
      expect(hits.first.item.name, 'فول مدمس');
    });

    test('an empty query returns nothing instead of the whole table', () {
      expect(searchFoods(table, '   '), isEmpty);
    });

    test('a food the member excluded never comes back', () {
      final List<FoodHit> hits =
          searchFoods(table, 'كشري', excluded: <String>{'eg-1'});
      expect(hits, isEmpty);
    });

    test('every word of the query has to land', () {
      expect(searchFoods(table, 'فول مدمس'), isNotEmpty);
      expect(searchFoods(table, 'فول كشري'), isEmpty);
    });

    test('an English word finds the Arabic row', () {
      final List<FoodHit> hits = searchFoods(table, 'chicken');
      expect(hits.first.item.name, 'صدور فراخ');
    });

    test('English is matched without case, and a word inside a longer name',
        () {
      expect(searchFoods(table, 'CHICKEN').first.item.name, 'صدور فراخ');
      expect(searchFoods(table, 'koshary').first.item.name, 'كشري');
      expect(searchFoods(table, 'breast').first.item.name, 'صدور فراخ');
    });

    test('the limit is honoured', () {
      expect(searchFoods(table, 'ا', limit: 2).length, lessThanOrEqualTo(2));
    });
  });
}
