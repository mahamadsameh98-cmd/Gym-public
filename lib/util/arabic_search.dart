/// One normaliser for every searchable list.
///
/// Arabic is written with letters that look the same and are not: أ إ آ ا, ى ي,
/// ة ه. A member types one and the list holds another, and the search finds
/// nothing for a name that is right there. Folding happens in one place so every
/// list behaves the same: gyms, trainers, nutritionists and the ad pickers.
library;

const List<String> _tashkeel = <String>[
  '\u064B', // fatha
  '\u064C', // damma
  '\u064D', // kasra
  '\u064E', // fatha
  '\u064F', // damma
  '\u0650', // kasra
  '\u0651', // shadda
  '\u0652', // sukun
  '\u0653', // maddah
  '\u0654', // hamza above
  '\u0655', // hamza below
  '\u0670', // superscript alef
  '\u0640', // tatweel
];

/// The form both the query and the field are compared in.
String normalizeArabic(String input) {
  String out = input.trim();
  for (final String mark in _tashkeel) {
    out = out.replaceAll(mark, '');
  }
  out = out
      .replaceAll(RegExp('[\u0623\u0625\u0622]'), '\u0627') // أ إ آ -> ا
      .replaceAll('\u0649', '\u064A') // ى -> ي
      .replaceAll('\u0629', '\u0647') // ة -> ه
      .replaceAll('\u0624', '\u0648') // ؤ -> و
      .replaceAll('\u0626', '\u064A'); // ئ -> ي
  // Runs of whitespace are one space, so "أيرون   هاوس" still matches.
  out = out.replaceAll(RegExp(r'\s+'), ' ');
  return out.toLowerCase();
}

/// Whether [field] matches [query] under the normaliser. An empty query matches
/// everything, which is what a list with no filter should do.
bool arabicMatches(String field, String query) {
  final String q = normalizeArabic(query);
  if (q.isEmpty) {
    return true;
  }
  return normalizeArabic(field).contains(q);
}
