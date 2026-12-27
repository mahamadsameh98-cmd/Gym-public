/// The plan a nutritionist writes for one member: seven days, each with the
/// meals as they were written, so the member reads it instead of rebuilding it.
/// One food and how much of it, in grams.
///
/// A meal written only as a name is a shortcut for a member who does not weigh
/// anything; the grams are how the plan says what he is actually going to eat.
class PlanItem {
  const PlanItem({required this.name, required this.grams});

  final String name;
  final double grams;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'grams': grams,
      };

  static PlanItem? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final Object? name = json['name'];
    final Object? grams = json['grams'];
    if (name is! String || name.trim().isEmpty || grams is! num) {
      return null;
    }
    return PlanItem(name: name.trim(), grams: grams.toDouble());
  }
}

class PlanMeal {
  const PlanMeal({
    required this.slot,
    required this.name,
    required this.kcal,
    this.note,
    this.items = const <PlanItem>[],
  });

  final String slot;
  final String name;
  final int kcal;

  /// The practical line: a swap, a timing, or what to do when the food is not
  /// at home.
  final String? note;

  /// What the meal is made of, in grams. Empty means the meal was written as a
  /// name only, which is a valid plan: a shortcut is not a missing meal.
  final List<PlanItem> items;

  bool get hasItems => items.isNotEmpty;
}

class PlanDay {
  const PlanDay({required this.label, required this.meals});

  final String label;
  final List<PlanMeal> meals;

  int get kcal => meals.fold(0, (int sum, PlanMeal m) => sum + m.kcal);
}

class WeeklyPlan {
  const WeeklyPlan({
    required this.id,
    required this.memberId,
    required this.nutritionist,
    required this.updated,
    required this.targetKcal,
    required this.days,
  });

  final String id;

  /// Whose plan this is. A plan is never read without a member.
  final String memberId;
  final String nutritionist;
  final String updated;
  final int targetKcal;
  final List<PlanDay> days;
}
