/// Turns what someone typed into something a stored name can be compared with.
///
/// Arabic is typed several ways for the same word: أ إ آ and ا are the same
/// letter to a reader, ة and ه are the same ending, ى and ي are the same letter
/// at the end of a word, and the diacritics are marks rather than letters. A
/// search that compares the letters as typed finds nothing and looks broken, so
/// both sides go through this first.
///
/// Latin is left alone except for case: a Latin query only finds a provider
/// whose Latin name is actually stored. Nothing here transliterates, because a
/// machine guess at an Arabic name's Latin spelling is a wrong answer dressed
/// as a search result.
String searchKey(String input) {
  final StringBuffer out = StringBuffer();
  for (final int rune in input.trim().toLowerCase().runes) {
    switch (rune) {
      case 0x0623: // أ
      case 0x0625: // إ
      case 0x0622: // آ
      case 0x0671: // ٱ
      case 0x0627: // ا
        out.writeCharCode(0x0627);
      case 0x0629: // ة
        out.writeCharCode(0x0647); // ه
      case 0x0649: // ى
        out.writeCharCode(0x064A); // ي
      case 0x0624: // ؤ
        out.writeCharCode(0x0648); // و
      case 0x0626: // ئ
        out.writeCharCode(0x064A); // ي
      case 0x0640: // ـ tatweel
        break;
      default:
        // Diacritics and the superscript marks carry no letter.
        if ((rune >= 0x064B && rune <= 0x0652) || rune == 0x0670) {
          break;
        }
        out.writeCharCode(rune);
    }
  }
  return out.toString();
}

/// Whether [query] matches any of the fields, after both sides are normalised.
bool matchesAny(String query, Iterable<String?> fields) {
  final String needle = searchKey(query);
  if (needle.isEmpty) {
    return true;
  }
  for (final String? field in fields) {
    if (field == null || field.isEmpty) {
      continue;
    }
    if (searchKey(field).contains(needle)) {
      return true;
    }
  }
  return false;
}

/// Digits only, so a phone typed with spaces or a leading + still matches.
String digitsOnly(String input) =>
    input.replaceAll(RegExp(r'[^0-9]'), '');
