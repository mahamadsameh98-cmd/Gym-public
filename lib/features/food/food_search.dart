/// The Arabic the search box compares against.
///
/// This is the same folding the table was built with, so a member typing
/// "كشرى" finds "كشري", and "أرز" finds "ارز". Diacritics and tatweel go, the
/// alef and hamza forms fold to one letter, ta marbuta folds to ha, alef
/// maqsura to ya, waw and ya hamza to their bare letters, and Arabic-Indic
/// digits become Latin.
///
/// The build folds Unicode NFKC first. That step is not in dart:core and is not
/// needed here: the table is stored in plain letters and an Arabic keyboard
/// types plain letters, so a query never arrives in presentation forms.
library;

import 'food_item.dart';

String normalizeFoodText(String text) {
  String s = text;
  // Latin is folded too, and more simply: case and runs of spaces are the
  // whole of it. "Chicken" and "chicken" are one word to a member.
  s = s.toLowerCase();
  s = s.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  s = s.replaceAll(RegExp(r'[أإآٱ]'), 'ا');
  s = s
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  s = s.replaceAllMapped(
    RegExp(r'[\u0660-\u0669]'),
    (Match m) => String.fromCharCode(m.group(0)!.runes.first - 0x0660 + 0x30),
  );
  s = s.replaceAllMapped(
    RegExp(r'[\u06F0-\u06F9]'),
    (Match m) => String.fromCharCode(m.group(0)!.runes.first - 0x06F0 + 0x30),
  );
  s = s.replaceAll(RegExp(r'\s+'), ' ');
  return s.trim();
}

/// One result, with the score that put it where it is.
class FoodHit {
  const FoodHit({required this.item, required this.score});

  final FoodItem item;
  final int score;
}

/// Search the table. An excluded food never comes back: the member took it off
/// his list, and a list that keeps showing it is a list he has to filter by eye.
List<FoodHit> searchFoods(
  List<FoodItem> items,
  String query, {
  Set<String> excluded = const <String>{},
  int limit = 60,
}) {
  final String q = normalizeFoodText(query);
  if (q.isEmpty) {
    return const <FoodHit>[];
  }
  final List<String> words = q.split(' ');
  final List<FoodHit> hits = <FoodHit>[];
  for (final FoodItem item in items) {
    if (excluded.contains(item.id)) {
      continue;
    }
    final int? score = _score(item, q, words);
    if (score != null) {
      hits.add(FoodHit(item: item, score: score));
    }
  }
  hits.sort((FoodHit a, FoodHit b) {
    final int byScore = b.score.compareTo(a.score);
    if (byScore != 0) {
      return byScore;
    }
    final int byLength = a.item.name.length.compareTo(b.item.name.length);
    if (byLength != 0) {
      return byLength;
    }
    return a.item.name.compareTo(b.item.name);
  });
  return hits.length > limit ? hits.sublist(0, limit) : hits;
}

int? _score(FoodItem item, String q, List<String> words) {
  final String name = item.searchName;
  final String synonyms = item.searchSynonyms;
  final String english = item.searchNameEn;
  final int? byEnglish = _scoreAgainst(english, '', q, words);
  if (byEnglish != null) {
    return byEnglish;
  }
  if (name == q) {
    return 100;
  }
  if (name.startsWith(q)) {
    return 88;
  }
  if (name.contains(q)) {
    return 74;
  }
  if (synonyms.isNotEmpty) {
    final List<String> each = synonyms.split(' ');
    if (each.contains(q)) {
      return 70;
    }
    if (synonyms.startsWith(q)) {
      return 62;
    }
    if (synonyms.contains(q)) {
      return 52;
    }
  }
  // Every word of the query has to land somewhere, so "فراخ مشوي" does not
  // return everything that is chicken.
  final String hay = '$name $synonyms $english';
  if (words.length > 1 && words.every(hay.contains)) {
    return 40;
  }
  return null;
}

/// The same comparison, against one language's name and its synonyms.
int? _scoreAgainst(
    String name, String synonyms, String q, List<String> words) {
  if (name.isEmpty) {
    return null;
  }
  if (name == q) {
    return 100;
  }
  if (name.startsWith(q)) {
    return 88;
  }
  // A word inside a longer name counts the same as a prefix of the whole:
  // "chicken" has to find "Chicken, broilers or fryers, breast".
  if (name.contains(' $q') || name.contains('$q,')) {
    return 80;
  }
  if (name.contains(q)) {
    return 74;
  }
  if (synonyms.isNotEmpty) {
    final List<String> each = synonyms.split(' ');
    if (each.contains(q)) {
      return 70;
    }
    if (synonyms.contains(q)) {
      return 52;
    }
  }
  return null;
}
