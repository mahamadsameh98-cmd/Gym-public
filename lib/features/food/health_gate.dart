/// A recorded health condition stops the automatic meal plan.
///
/// The plan is arithmetic over a food table: it knows calories, not diabetes,
/// not blood pressure, not a pregnancy, not a kidney. So the moment the member
/// has written a condition into his nutrition intake, the screen refuses to
/// hand him a day built that way and sends him to the specialist who owns the
/// plan instead. The table and the search keep working: reading what a food
/// costs is not advice.
library;

import '../../data/api_client.dart';
import '../../models/nutrition_follow_up.dart';

/// The conditions the member recorded, in the order he ticked them, with the
/// free-text box last when it holds anything. Nothing is invented here: an
/// empty intake is an empty list.
List<String> conditionsOf(IntakeForm? form) {
  if (form == null) {
    return const <String>[];
  }
  return <String>[
    for (final String c in form.conditions)
      if (c.trim().isNotEmpty) c.trim(),
    if (form.otherCondition.trim().isNotEmpty) form.otherCondition.trim(),
  ];
}

/// True when an automatic plan would be answering a question the table cannot
/// answer.
bool needsSpecialist(List<String> conditions) => conditions.isNotEmpty;

/// Read the member's intake and take the conditions out of it. No intake means
/// no conditions: the form only exists once a specialist opened it.
Future<List<String>> loadRecordedConditions(ApiClient api) async {
  final String memberId = (await api.currentMember()).id;
  final IntakeForm? form = await api.intake(memberId: memberId, as: Actor.member);
  return conditionsOf(form);
}
