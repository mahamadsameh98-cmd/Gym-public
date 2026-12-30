/// Loading the food table, and the list of foods the member does not want.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'food_item.dart';
import 'food_search.dart';

/// Where the table lives. One asset, shipped with the app, so the search works
/// with no network and no request per keystroke.
const String foodTableAsset = 'assets/food/foods_eg.json';

class FoodCatalog {
  FoodCatalog._(this.table);

  final FoodTable table;

  List<FoodItem> get items => table.items;

  static FoodCatalog parse(String raw) {
    final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
    final List<dynamic> rows = json['items'] as List<dynamic>? ?? <dynamic>[];
    final List<FoodItem> items = <FoodItem>[];
    for (final dynamic row in rows) {
      final Map<String, dynamic> map = row as Map<String, dynamic>;
      final Map<String, dynamic> source =
          (map['source'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      final List<dynamic> rawMeasures =
          (map['measures'] as List<dynamic>?) ?? <dynamic>[];
      final List<FoodMeasure> measures = <FoodMeasure>[
        for (final dynamic m in rawMeasures)
          FoodMeasure.fromJson(m as Map<String, dynamic>),
      ];
      if (measures.isEmpty) {
        // A row with no measure can never be put on a plate, so it would be a
        // result that leads nowhere. The table is built without any.
        continue;
      }
      final String name = (map['name'] as String? ?? '').trim();
      final List<String> synonyms = <String>[
        for (final dynamic s in (map['synonyms'] as List<dynamic>?) ?? <dynamic>[])
          (s as String).trim(),
      ].where((String s) => s.isNotEmpty).toList(growable: false);
      items.add(FoodItem(
        id: map['id'] as String? ?? '',
        name: name,
        nameEn: (map['nameEn'] as String? ?? '').trim(),
        synonyms: synonyms,
        category: map['category'] as String? ?? '',
        categoryName: map['categoryName'] as String? ?? '',
        per100: FoodMacros.fromJson(
            (map['per100'] as Map<String, dynamic>?) ?? <String, dynamic>{}),
        measures: measures,
        computed: (source['kind'] as String? ?? '') == 'computed',
        sourceId: source['id'] as String? ?? '',
        credit: source['credit'] as String? ?? '',
        recipe: <RecipeLine>[
          for (final dynamic r
              in (source['recipe'] as List<dynamic>?) ?? <dynamic>[])
            RecipeLine.fromJson(r as Map<String, dynamic>),
        ],
        searchName: normalizeFoodText(name),
        searchSynonyms: normalizeFoodText(synonyms.join(' ')),
        searchNameEn:
            normalizeFoodText((map['nameEn'] as String? ?? '').trim()),
      ));
    }
    return FoodCatalog._(FoodTable(
      items: items,
      version: json['version']?.toString() ?? '',
      license: json['license'] as String? ?? '',
    ));
  }

  static Future<FoodCatalog> load({AssetBundle? bundle}) async {
    final String raw =
        await (bundle ?? rootBundle).loadString(foodTableAsset);
    return parse(raw);
  }
}
