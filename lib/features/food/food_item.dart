/// One row of the Egyptian food table that ships inside the app.
///
/// The numbers are USDA FoodData Central's, per 100 g, and the source is public
/// domain (CC0). The Arabic name, the Egyptian synonyms and the household
/// measures are ours. A dish that USDA does not carry keeps its recipe, so the
/// figure on screen can be traced to the ingredients it was computed from
/// instead of appearing from nowhere.
library;

double _num(Object? value) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value) ?? 0;
  }
  return 0;
}

/// The four numbers a member reads, plus fibre.
class FoodMacros {
  const FoodMacros({
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carb,
    required this.fiber,
  });

  factory FoodMacros.fromJson(Map<String, dynamic> json) => FoodMacros(
        kcal: _num(json['kcal']),
        protein: _num(json['protein']),
        fat: _num(json['fat']),
        carb: _num(json['carb']),
        fiber: _num(json['fiber']),
      );

  final double kcal;
  final double protein;
  final double fat;
  final double carb;
  final double fiber;

  /// The same food in another weight. A portion is a weight, so one
  /// multiplication covers it and no screen keeps its own table.
  FoodMacros scaled(double grams) {
    final double f = grams / 100;
    return FoodMacros(
      kcal: kcal * f,
      protein: protein * f,
      fat: fat * f,
      carb: carb * f,
      fiber: fiber * f,
    );
  }
}

/// A household measure: the plate, the cup, the piece. Grams, because the
/// numbers are per 100 g and a member weighs food in his kitchen, not in grams
/// on a scale.
class FoodMeasure {
  const FoodMeasure({required this.label, required this.grams});

  factory FoodMeasure.fromJson(Map<String, dynamic> json) => FoodMeasure(
        label: (json['label'] as String? ?? '').trim(),
        grams: _num(json['grams']),
      );

  final String label;
  final double grams;
}

/// One ingredient of a dish that was computed rather than read from a row.
class RecipeLine {
  const RecipeLine({
    required this.name,
    required this.fdcId,
    required this.grams,
    required this.cookedGrams,
  });

  factory RecipeLine.fromJson(Map<String, dynamic> json) => RecipeLine(
        name: json['name'] as String? ?? '',
        fdcId: json['fdcId'] as String? ?? '',
        grams: _num(json['grams']),
        cookedGrams: _num(json['cookedGrams']),
      );

  final String name;
  final String fdcId;
  final double grams;

  /// The weight after cooking, for a dry grain or legume. Zero when the
  /// ingredient is used as it is.
  final double cookedGrams;
}

class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    this.nameEn = '',
    required this.synonyms,
    required this.category,
    required this.categoryName,
    required this.per100,
    required this.measures,
    required this.computed,
    required this.sourceId,
    required this.credit,
    required this.recipe,
    required this.searchName,
    required this.searchSynonyms,
    this.searchNameEn = '',
  });

  final String id;
  final String name;

  /// The English name. USDA's own description for a food it publishes, and our
  /// translation for a dish it does not. A member types "chicken" as readily as
  /// «فراخ», so the search reads both.
  final String nameEn;
  final List<String> synonyms;
  final String category;
  final String categoryName;
  final FoodMacros per100;
  final List<FoodMeasure> measures;

  /// True when the row is a dish we computed from its ingredients; false when
  /// USDA published the numbers for the food itself.
  final bool computed;
  final String sourceId;
  final String credit;
  final List<RecipeLine> recipe;

  /// The name and the synonyms as the search compares them, folded by the same
  /// function the table was built with.
  final String searchName;
  final String searchSynonyms;

  /// The English name, folded the same way.
  final String searchNameEn;

  FoodMeasure get measure => measures.first;

  double kcalFor(FoodMeasure measure) => per100.scaled(measure.grams).kcal;

  /// The line a result row prints: what one measure of this food costs.
  String measureLine(FoodMeasure measure) =>
      '${measure.label} ${_trim(measure.grams)} جم';
}

String _trim(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

/// The whole table, with the categories it came with.
class FoodTable {
  FoodTable({required this.items, required this.version, required this.license});

  final List<FoodItem> items;
  final String version;
  final String license;

  late final Map<String, FoodItem> byId = <String, FoodItem>{
    for (final FoodItem item in items) item.id: item,
  };

  /// Categories in the order the table lists them, each with its own rows, so a
  /// filter reads in the same order every time the screen opens.
  List<FoodCategory> get categories {
    final Map<String, FoodCategory> found = <String, FoodCategory>{};
    for (final FoodItem item in items) {
      final FoodCategory? existing = found[item.category];
      if (existing == null) {
        found[item.category] = FoodCategory(
          id: item.category,
          name: item.categoryName,
          items: <FoodItem>[item],
        );
      } else {
        existing.items.add(item);
      }
    }
    return found.values.toList(growable: false);
  }

  FoodItem? operator [](String id) => byId[id];
}

class FoodCategory {
  FoodCategory({required this.id, required this.name, required this.items});

  final String id;
  final String name;
  final List<FoodItem> items;
}
