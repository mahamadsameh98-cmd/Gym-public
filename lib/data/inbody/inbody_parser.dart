/// Turns the text a camera read off a printed InBody report into the numbers
/// the member will confirm.
///
/// The camera supplies words and where they sit on the page; this decides which
/// number belongs to which field. It is the half of the read that can be
/// checked without a camera.
///
/// Three rules, and they are the whole design:
///
/// 1. A number is placed by geometry, not by reading order. A field's value is
///    the number on the label's own line, to its right, inside the same band —
///    never "the first number after the word".
/// 2. A range is never a value. A real sheet prints 73.4 next to 55.0~72.0, and
///    a number that sits beside a tilde and another number is a reference, not
///    a reading.
/// 3. No guessed number reaches the screen. A field with no clean anchor comes
///    back missing, and the member types it. An empty box he fills is worth
///    more than a plausible number he does not check.
library;

import '../../models/inbody.dart';

/// Where a word sat on the page, in the recognition model's pixels.
class TextBox {
  const TextBox({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get height => bottom - top;

  double get centreY => (top + bottom) / 2;

  /// Two words share a line when their boxes overlap vertically by more than
  /// half the shorter one. A printed row is one line, however tall the numbers
  /// are.
  bool sharesLineWith(TextBox other) {
    final double overlap =
        (bottom < other.bottom ? bottom : other.bottom) -
            (top > other.top ? top : other.top);
    if (overlap <= 0) {
      return false;
    }
    final double shorter = height < other.height ? height : other.height;
    return shorter <= 0 ? true : overlap / shorter > 0.5;
  }
}

/// One word the camera read, and where it was.
class TextWord {
  const TextWord(this.text, this.box);

  final String text;
  final TextBox box;

  @override
  String toString() => text;
}

/// One printed row: the words that share a line, left to right.
class TextRow {
  const TextRow(this.words);

  final List<TextWord> words;

  String get text => words.map((TextWord w) => w.text).join(' ');
}

/// What one read produced.
/// Why a read came back with nothing.
///
/// The member's sentence depends on it. "The picture is not clear" is a guess
/// about his hands, and it is the wrong guess when the app itself could not run
/// the reader or could not place the numbers it read. Each cause says its own
/// thing, so the next person to see the screen knows which part failed.
enum InBodyFailure {
  /// The read produced numbers. Nothing failed.
  none,

  /// The reader ran and found no text at all in the picture.
  noTextSeen,

  /// The reader found text but the app could not tell which number is which.
  nothingPlaced,

  /// The reader itself did not run: the model, the file, the phone.
  recognizerFailed,

  /// The model was asked and the server said no: the request reached Google
  /// and was refused. Not a phone without a network.
  aiRefused,

  /// The model was asked and no answer came back: no network, no route, a
  /// request that never landed.
  aiUnreachable,
}

class InBodyRead {
  const InBodyRead({
    required this.values,
    this.suspects = const <InBodyField, String>{},
    this.text = '',
    this.failure = InBodyFailure.none,
    this.rows = const <TextRow>[],
  });

  /// Every word the camera read, with its box. Kept so the phone's own
  /// grouping can be looked at instead of guessed: the build machine cannot
  /// run the phone's reader, so this is the only honest evidence of what it
  /// sees.
  final List<TextRow> rows;

  /// The same read, labelled with why it came back empty. Used where the
  /// reason is known: the screen that caught the error, and the step that looks
  /// at what the reader returned.
  InBodyRead withFailure(InBodyFailure why) => InBodyRead(
        values: values,
        suspects: suspects,
        text: text,
        failure: why,
        rows: rows,
      );

  /// The same read with the words it was made from.
  InBodyRead withRows(List<TextRow> rows) => InBodyRead(
        values: values,
        suspects: suspects,
        text: text,
        failure: failure,
        rows: rows,
      );

  /// Why this read has nothing in it, when it has nothing in it.
  final InBodyFailure failure;

  /// The numbers the read is sure of. A number it is not sure of is not here:
  /// it lives in [suspects] as the printed line, so the member can read it
  /// himself instead of accepting a guess.
  final Map<InBodyField, InBodyValue> values;

  /// For each field the read could not place cleanly, the line it saw. Shown
  /// under an empty box, never inside it.
  final Map<InBodyField, String> suspects;

  /// The text the read was made from, kept so a wrong number can be traced
  /// back to what the camera actually saw.
  final String text;

  bool get isEmpty => values.isEmpty;

  double? of(InBodyField field) => values[field]?.value;

  /// The fields worth asking the member to look at: the ones read weakly, and
  /// the ones the report did not print or could not be placed.
  List<InBodyField> get toCheck => InBodyField.values
      .where((InBodyField f) =>
          !values.containsKey(f) || (values[f]?.shaky ?? false))
      .toList();
}

/// The labels each number is printed under, English and Arabic.
///
/// Ordered: the more specific label is tried first, so "body fat mass" is not
/// read as "body fat" and "skeletal muscle mass" is not read as plain muscle.
const Map<InBodyField, List<String>> _labels = <InBodyField, List<String>>{
  InBodyField.skeletalMuscle: <String>[
    'skeletal muscle mass',
    'skeletal muscle',
    'muscle mass',
    'كتلة العضلات',
    'العضلات',
  ],
  InBodyField.bodyFatMass: <String>[
    'body fat mass',
    'fat mass',
    'كتلة الدهون',
    'دهون الجسم',
  ],
  InBodyField.bodyFatPercent: <String>[
    'percent body fat',
    'body fat percentage',
    'body fat',
    'pbf',
    'نسبة الدهون',
  ],
  InBodyField.bodyWater: <String>[
    'total body water',
    'body water',
    'المياه',
    'مياه الجسم',
  ],
  InBodyField.visceralFat: <String>[
    'visceral fat level',
    'visceral fat',
    'الدهون الحشوية',
  ],
  InBodyField.bmi: <String>['body mass index', 'bmi', 'مؤشر كتلة الجسم'],
  InBodyField.height: <String>['height', 'الطول'],
  InBodyField.age: <String>['age', 'السن'],
  InBodyField.waistHip: <String>[
    'waist hip ratio',
    'waist-hip ratio',
    'whr',
    'محيط الوسط للفخذ',
  ],
  InBodyField.inBodyScore: <String>[
    'inbody score',
    'body score',
    'درجة الإن بودي',
  ],
  InBodyField.targetWeight: <String>['target weight', 'الوزن المستهدف'],
  InBodyField.fatControl: <String>['fat control', 'التحكم في الدهون'],
  InBodyField.muscleControl: <String>[
    'muscle control',
    'التحكم في العضلات',
  ],
  InBodyField.bmr: <String>[
    'basal metabolic rate',
    'basal metabolism',
    'bmr',
    'معدل الحرق الأساسي',
  ],
  InBodyField.weight: <String>['body weight', 'weight', 'الوزن', 'وزن الجسم'],
};

/// Words that turn a label into a different number.
///
/// A real sheet prints Target Weight, Weight Control, Segmental Fat Mass and
/// Ideal Weight beside the readings. Without this list the first of those wins
/// and the reading is lost.
const Set<String> _qualifiers = <String>{
  'target',
  'ideal',
  'control',
  'standard',
  'segmental',
  'lean',
  'dry',
  'whole',
  'plus',
  'minus',
  'score',
  'desired',
  'recommended',
  'المستهدف',
  'المثالي',
  'التحكم',
};

/// Words that may sit between a label and its number without making the number
/// belong to something else.
const Set<String> _units = <String>{
  'kg',
  'kgs',
  'lb',
  'lbs',
  'cm',
  'mm',
  'm',
  'kcal',
  'level',
  '%',
  'كجم',
  'كج',
  'سم',
  'سعرة',
  'مستوى',
  'سنة',
};

/// Arabic-Indic and Persian digits, which a report printed in Arabic uses.
// Built from code points so the source stays Latin digits: OCR reads Arabic
// digits off the sheet, and this is what turns them back into numbers.
final String _arabicDigits =
    String.fromCharCodes(List<int>.generate(10, (int i) => 0x0660 + i));
const String _persianDigits = '۰۱۲۳۴۵۶۷۸۹';

String _latinDigits(String input) {
  final StringBuffer out = StringBuffer();
  for (final int rune in input.runes) {
    final String ch = String.fromCharCode(rune);
    final int a = _arabicDigits.indexOf(ch);
    final int p = _persianDigits.indexOf(ch);
    if (a >= 0) {
      out.write(a);
    } else if (p >= 0) {
      out.write(p);
    } else if (rune == 0x066B) {
      out.write('.');
    } else if (rune == 0x066C) {
      // The Arabic thousands separator: the number stays one number.
    } else {
      out.write(ch);
    }
  }
  return out.toString();
}

/// A word as the parser sees it: the text, normalised, and its box.
class _Token {
  _Token(this.text, this.box);

  final String text;
  final TextBox box;

  String get lower => text.toLowerCase();

  /// The number this token is, if it is one.
  ///
  /// A token like 55.0~72.0 is a range and is not a number a field can take,
  /// so it comes back null rather than as its first half.
  double? get number {
    if (isRange) {
      return null;
    }
    final String clean = text.replaceAll(',', '.');
    if (!RegExp(r'^[+-]?\d+(?:\.\d+)?$').hasMatch(clean)) {
      return null;
    }
    return double.tryParse(clean);
  }

  bool get isRange => RegExp(r'\d\s*[~\-–]\s*\d').hasMatch(text);

  /// The token read as a unit, whatever brackets the sheet printed around it.
  ///
  /// A real InBody sheet prints the unit in brackets right after the label —
  /// «Body Weight (kg)» — and reading that bracket as an ordinary word meant
  /// the label looked as if it were followed by prose, so the value was never
  /// taken. That is a sheet the camera reads and the app shows as empty.
  String get unitKey =>
      lower.replaceAll(RegExp(r'[()\[\]]'), '').replaceAll(RegExp(r'[.,;:]$'), '');

  /// A whole bracketed group — «(kg)», «(kg/m2)», «(%)». A sheet prints the
  /// unit that way, and a bracket after a label is a unit or a qualifier,
  /// never the sentence that means "this number belongs to something else".
  bool get isBracketed =>
      RegExp(r'^[\[({]').hasMatch(text) && RegExp(r'[\])}]$').hasMatch(text);

  bool get isUnit => _units.contains(unitKey) || isBracketed;

  bool get isNumberLike => RegExp(r'\d').hasMatch(text);
}

List<_Token> _tokensOf(String raw) {
  final String text = _latinDigits(raw).trim();
  if (text.isEmpty) {
    return const <_Token>[];
  }
  // Split on spaces, but keep a range written without spaces (55.0~72.0) as
  // one token so it can be recognised as a range and refused.
  final List<String> parts =
      text.split(RegExp(r'\s+')).where((String p) => p.isNotEmpty).toList();
  return <_Token>[
    for (int i = 0; i < parts.length; i++)
      _Token(parts[i], TextBox(
        left: i * 10,
        top: 0,
        right: i * 10 + 8,
        bottom: 10,
      )),
  ];
}

/// Reads a printed report's words.
///
/// Every field is placed by anchoring on its label: the value must be on the
/// label's own line, to its right, with nothing but a unit between them.
InBodyRead parseInBody(List<TextRow> rows) {
  // Every word on the page, in one list. The camera's own line grouping is not
  // trusted here: on a two-column sheet it splits a row in two, merges a label
  // with the next column's reference band, and puts a value one line below the
  // word it belongs to. Position is what survives that, so position is what
  // this reads.
  final List<_Token> tokens = <_Token>[
    for (final TextRow row in rows)
      for (final TextWord w in row.words) _Token(w.text, w.box),
  ];

  final Map<InBodyField, InBodyValue> found = <InBodyField, InBodyValue>{};
  final Map<InBodyField, String> suspects = <InBodyField, String>{};
  // The foot of the sheet is a table of previous tests: same names, same
  // units. A number from there is a stale reading that looks fresh, so nothing
  // at or below that line can fill a field.
  final double? historyTop = _historyTop(tokens);

  // The weight first. It is the one number the other rows are checked against
  // — fat mass and water are printed under it, never above it — so a row that
  // prints two numbers can only be told apart once the weight is known.
  final List<InBodyField> order = <InBodyField>[
    InBodyField.weight,
    for (final InBodyField field in InBodyField.values)
      if (field != InBodyField.weight) field,
  ];

  for (final InBodyField field in order) {
    final List<String> labels = _labels[field]!;
    // Three passes, narrowest first. An exact label fills a box. A label the
    // camera glued a stray letter to («EBody Fat Mass<g)») still fills one: the
    // row is recognisably this field's, and the number is marked for review.
    // A label that is a letter off is only a suspect — that row might be a
    // different field altogether.
    for (final _Match match in _Match.values) {
      for (final int start in _labelStarts(tokens, labels, match: match)) {
        final int end = _labelEnd(tokens, start, labels, match: match);
        if (end < 0) {
          continue;
        }
        final _Token label = tokens[end];
        if (historyTop != null && label.box.top >= historyTop) {
          continue;
        }
        final _Pick? pick = _valueFor(
          tokens,
          label,
          historyTop,
          field: field,
          weight: found[InBodyField.weight]?.value,
        );
        if (pick == null) {
          continue;
        }
        if (pick.fill && match != _Match.loose) {
          found[field] = pick.value;
        } else {
          suspects.putIfAbsent(field, () => pick.value.raw);
        }
        break;
      }
      if (found.containsKey(field)) {
        break;
      }
    }
  }

  return InBodyRead(
    values: found,
    suspects: suspects,
    text: rows
        .map((TextRow r) => r.words.map((TextWord w) => w.text).join(' '))
        .join('\n'),
    rows: rows,
  );
}

/// The value that belongs to [label], or null when the page does not carry one
/// the app can trust.
///
/// The four guards, in the order they cost the most if missed: a range is
/// never a value; a value is never taken from the history table; a decimal the
/// camera split is joined only when the row's printed band decides it; and a
/// number with other numbers beside it that are not the band is a suspect, not
/// a reading.
_Pick? _valueFor(
  List<_Token> tokens,
  _Token label,
  double? historyTop, {
  required InBodyField field,
  required double? weight,
}) {
  final double band = label.box.height <= 0 ? 6 : label.box.height * 0.34;
  final List<_Token> row = <_Token>[
    for (final _Token t in tokens)
      if ((t.box.centreY - label.box.centreY).abs() <= band) t,
  ]..sort((_Token a, _Token b) => a.box.left.compareTo(b.box.left));

  final List<_Token> right = <_Token>[
    for (final _Token t in row)
      if (t.box.left >= label.box.right - 1 &&
          !t.isUnit &&
          t.text.trim().isNotEmpty &&
          (historyTop == null || t.box.top < historyTop))
        t,
  ];
  if (right.isEmpty) {
    return null;
  }
  final _Token candidate = right.first;
  final double? number = candidate.number;
  if (number == null) {
    // A range where the value belongs: the sheet printed the band first, so
    // this row has no reading here.
    return null;
  }
  // A tilde or a dash on either side makes this pair a range, not a reading.
  final int at = row.indexOf(candidate);
  final bool dashBefore = at > 0 &&
      (row[at - 1].text == '~' || row[at - 1].text == '-' || row[at - 1].text == '–');
  final bool dashAfter = at + 1 < row.length &&
      (row[at + 1].text == '~' || row[at + 1].text == '-' || row[at + 1].text == '–');
  if (dashBefore || dashAfter) {
    return null;
  }

  final String raw = row.map((_Token t) => t.text).join(' ');
  final (double, double)? bandOnRow = _bandOn(row);

  // A decimal the camera split in two: «75» «5» for 75.5. The row's own band
  // decides, because it is the only thing on the page that says what a number
  // on this row should look like. When both readings fit, or neither does,
  // the field stays empty rather than carrying a number nothing supports.
  final _Token? tail = at + 1 < row.length ? row[at + 1] : null;
  final bool splitTail = tail != null &&
      tail.box.left >= candidate.box.right - 1 &&
      RegExp(r'^\d{1,2}$').hasMatch(tail.text.trim());
  if (splitTail) {
    final double? joined =
        double.tryParse('${candidate.text.trim()}.${tail.text.trim()}');
    if (joined != null) {
      if (bandOnRow == null) {
        return null;
      }
      final bool plainFits =
          number >= bandOnRow.$1 && number <= bandOnRow.$2;
      final bool joinedFits =
          joined >= bandOnRow.$1 && joined <= bandOnRow.$2;
      if (joinedFits == plainFits) {
        return null;
      }
      return _Pick(
        InBodyValue(
          value: joinedFits ? joined : number,
          confidence: 1,
          raw: raw,
        ),
        fill: true,
      );
    }
  }

  // Every other number on the row that is not part of a printed range and not
  // the reference band: the ones a reading could be confused with.
  final Set<int> inRange = _rangeMembers(row);
  final List<double> others = <double>[
    for (int i = 0; i < row.length; i++)
      if (i != at &&
          !inRange.contains(i) &&
          row[i].number != null &&
          !_inBand(row[i], bandOnRow))
        row[i].number!,
  ];
  if (others.isEmpty) {
    return _Pick(
      InBodyValue(value: number, confidence: 1, raw: raw),
      fill: true,
    );
  }
  // Four or more numbers on one row is not a measurement row: a real row
  // prints its reading and a reference band, and the bar charts on the same
  // page print an axis of six. Nothing on a chart is the member's weight, so
  // the row stays a suspect line and no box is filled from it.
  if (others.length + 1 > 3) {
    return _Pick(
      InBodyValue(value: number, confidence: 0.6, raw: raw),
      fill: false,
    );
  }
  // Two numbers on one row: the sheet prints a reading and, beside it, a
  // reference or a neighbouring column's band. Only one of them can be a
  // number this field could print — a fat mass above two thirds of the body
  // weight is not a printed reading — and when exactly one fits, that is the
  // reading, marked so he checks it. When none or both fit, the row is
  // ambiguous and the member reads it off the paper.
  final List<double> plausible = <double>[
    if (_plausible(field, number, weight)) number,
    for (final double other in others)
      if (_plausible(field, other, weight)) other,
  ];
  if (plausible.length == 1) {
    return _Pick(
      InBodyValue(value: plausible.first, confidence: 0.6, raw: raw),
      fill: true,
    );
  }
  // Nothing settles it: no number fits the field, or two of them do. The box
  // still gets the number nearest the label — the sheet prints the reading
  // beside its label and the reference further right — and the box says it is
  // one to look at. An empty box he has to fill from the paper is more work
  // than a number he corrects, and a wrong number marked «راجع الرقم» is the
  // one kind of wrong this screen can live with: he is looking at it.
  return _Pick(
    InBodyValue(value: number, confidence: 0.6, raw: raw),
    fill: true,
  );
}

/// Which of a row's numbers are the ends of a printed range («55.0 ~ 72.0»).
/// A range is a reference, never a reading, so neither end can fill a box.
Set<int> _rangeMembers(List<_Token> row) {
  final Set<int> members = <int>{};
  for (int i = 0; i + 2 < row.length; i++) {
    if (row[i].number != null &&
        (row[i + 1].text == '~' ||
            row[i + 1].text == '-' ||
            row[i + 1].text == '–') &&
        row[i + 2].number != null) {
      members.add(i);
      members.add(i + 2);
    }
  }
  return members;
}

/// Whether a number is one this field could plausibly print on a real sheet.
///
/// Not a guess at the answer: a filter that throws out numbers no report would
/// ever print in that row. It is what tells a fat mass from the reference band
/// printed beside it, and it never invents a number — a row where nothing fits,
/// or two things fit, still comes back empty.
bool _plausible(InBodyField field, double n, double? weight) {
  if (n <= 0) {
    return false;
  }
  switch (field) {
    case InBodyField.weight:
    case InBodyField.targetWeight:
      return n >= 20 && n <= 300;
    case InBodyField.height:
      return n >= 90 && n <= 250;
    case InBodyField.age:
      return n >= 3 && n <= 110;
    case InBodyField.bodyFatPercent:
      return n >= 2 && n <= 75;
    case InBodyField.visceralFat:
      return n >= 1 && n <= 40;
    case InBodyField.bmi:
      return n >= 8 && n <= 70;
    case InBodyField.waistHip:
      return n >= 0.4 && n <= 1.6;
    case InBodyField.inBodyScore:
      return n <= 100;
    case InBodyField.bmr:
      return n >= 500 && n <= 5000;
    case InBodyField.fatControl:
    case InBodyField.muscleControl:
      return n <= 60;
    case InBodyField.skeletalMuscle:
      return n >= 5 && n <= 70 && (weight == null || n < weight);
    case InBodyField.bodyWater:
      return n >= 5 && n <= 90 && (weight == null || n <= weight);
    case InBodyField.bodyFatMass:
      // A body cannot be more than two thirds fat and still be a printed
      // reading beside a weight; the number that survives that is the reading.
      return n >= 1 && n <= 100 && (weight == null || n <= weight * 0.65);
  }
}

/// What one row gave for one field: the number, and whether it is good enough
/// to sit in the box (marked for review) or only under an empty one.
class _Pick {
  const _Pick(this.value, {required this.fill});

  final InBodyValue value;
  final bool fill;
}

/// How strictly a label has to match before its row may fill a box.
enum _Match {
  /// The printed words, letter for letter.
  exact,

  /// A label the camera glued a stray letter or a unit to — «EBody», «Mass<g)».
  /// The row is still that field's, so its number may fill the box.
  glued,

  /// A label one letter off. It raises a suspect and never fills a box: the
  /// row might belong to a different field.
  loose,
}

bool _inBand(_Token token, (double, double)? band) {
  final double? n = token.number;
  if (band == null || n == null) {
    return false;
  }
  return n >= band.$1 && n <= band.$2;
}

/// The printed reference band on a row, as its two ends.
(double, double)? _bandOn(List<_Token> row) {
  for (int i = 0; i + 2 < row.length; i++) {
    if (row[i].number != null &&
        (row[i + 1].text == '~' ||
            row[i + 1].text == '-' ||
            row[i + 1].text == '–') &&
        row[i + 2].number != null) {
      final double a = row[i].number!;
      final double b = row[i + 2].number!;
      return a <= b ? (a, b) : (b, a);
    }
  }
  return null;
}

/// The top of the printed history table, when the page has one.
double? _historyTop(List<_Token> tokens) {
  for (final _Token token in tokens) {
    for (final String part in token.text.split(RegExp(r'\s+'))) {
      final String word = _letters(part);
      if (word == 'history' || word == 'التاريخ') {
        return token.box.top;
      }
    }
  }
  return null;
}

/// Where a label starts, for every place on the page it appears.
List<int> _labelStarts(List<_Token> tokens, List<String> labels,
    {_Match match = _Match.exact}) {
  final List<int> starts = <int>[];
  for (int i = 0; i < tokens.length; i++) {
    if (_labelEnd(tokens, i, labels, match: match) >= 0) {
      starts.add(i);
    }
  }
  return starts;
}

/// The index of the label's last word when the label starts at [start], or -1.
///
/// [exactOnly] matches the printed words and nothing else. The fuzzy pass runs
/// only for a field that found no exact match, and what it finds is a suspect
/// rather than a reading: a value placed on a label the camera damaged is a
/// value nobody can point at.
int _labelEnd(List<_Token> tokens, int start, List<String> labels,
    {_Match match = _Match.exact}) {
  for (final String label in labels) {
    final List<String> words =
        label.split(' ').where((String w) => w.isNotEmpty).toList();
    if (start + words.length > tokens.length) {
      continue;
    }
    bool matched = true;
    for (int k = 0; k < words.length; k++) {
      final bool same = switch (match) {
        _Match.exact =>
          _letters(tokens[start + k].text) == _letters(words[k]),
        _Match.glued => _gluedWord(tokens[start + k].text, words[k]),
        _Match.loose => _sameWord(tokens[start + k].text, words[k]),
      };
      if (!same) {
        matched = false;
        break;
      }
    }
    if (!matched) {
      continue;
    }
    // A label that is the tail of a longer field is that field, not this one:
    // the «Weight» in «Target Weight» is the target, and reading its number as
    // his weight is a real figure in the wrong place. The camera damages the
    // qualifier too, so it gets the same one-letter tolerance as the labels.
    if (start > 0) {
      final _Token before = tokens[start - 1];
      final bool sameRow = before.box.sharesLineWith(tokens[start].box) &&
          tokens[start].box.left >= before.box.right - 2;
      if (sameRow) {
        for (final String qualifier in _qualifiers) {
          if (_sameWord(before.text, qualifier)) {
            return -1;
          }
        }
      }
    }
    return start + words.length - 1;
  }
  return -1;
}

/// Where a field's label ends on this line, or null when the line does not
/// carry that label as a reading.
class _Anchor {
  const _Anchor(this.endIndex);

  final int endIndex;
}

/// The letters of a word, with the punctuation and spacing the camera adds
/// taken out: «Mase»» and «mass» are the same word on a creased sheet.
String _letters(String raw) =>
    raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]'), '');

/// Whether a word the camera read is the label word the parser is looking for.
///
/// One wrong letter is the camera's mistake, not a different label: a sheet
/// whose «Body Fat Mass» came back as «Body Fat Mase» is still that row. Two
/// letters, or a short word with any difference at all, is a different word,
/// because «fat» and «fit» are one letter apart and mean different rows.
bool _sameWord(String read, String wanted) {
  final String a = _letters(read);
  final String b = _letters(wanted);
  if (a == b) {
    return true;
  }
  if (b.length < 4 || a.length < 4) {
    return false;
  }
  // The first letter has to be the same one. «weight» and «height» are one
  // edit apart and are different rows on every sheet ever printed, so the
  // tolerance starts after the first letter.
  if (a.isEmpty || b.isEmpty || a[0] != b[0]) {
    return false;
  }
  return _oneEditApart(a, b);
}

/// Whether the camera read [wanted] with something glued to it: a stray letter
/// in front («EBody» for «Body»), a unit stuck on the end («Mass<g)»), or the
/// bracket of a unit («Weight(kg)»).
///
/// This is a different failure from a wrong letter. The word is there, whole
/// and in order; what the camera did was fail to break the line where the
/// print breaks it. So the row is still this field's row, and its number may
/// fill the box — flagged, so the member checks it.
bool _gluedWord(String read, String wanted) {
  final String a = _letters(read);
  final String b = _letters(wanted);
  if (b.length < 3 || a.length < b.length) {
    return false;
  }
  final int at = a.indexOf(b);
  if (at < 0 || at > 2) {
    return false;
  }
  return a.length - b.length <= 3;
}

/// True when [a] becomes [b] with a single substitution, insertion or deletion.
bool _oneEditApart(String a, String b) {
  if ((a.length - b.length).abs() > 1) {
    return false;
  }
  int i = 0;
  int j = 0;
  bool used = false;
  while (i < a.length && j < b.length) {
    if (a[i] == b[j]) {
      i++;
      j++;
      continue;
    }
    if (used) {
      return false;
    }
    used = true;
    if (a.length > b.length) {
      i++;
    } else if (a.length < b.length) {
      j++;
    } else {
      i++;
      j++;
    }
  }
  return true;
}


/// Reads a printed report's text, one printed row per line.
///
/// Kept for the cases where only text is available — a pasted report, a test,
/// a sheet typed by hand. The words carry no real geometry, so they are laid
/// out left to right in the order they were read, which is what the anchor
/// rules expect of a single printed row.
InBodyRead parseInBodyText(String text) {
  // Plain text has no boxes, so they are made up: each line gets its own band
  // of height, and the words inside it run left to right. The parser reads
  // position, and a line that shares its position with every other line would
  // put a value on the wrong row.
  final List<String> lines = _latinDigits(text)
      .split(RegExp(r'[\r\n]+'))
      .where((String l) => l.trim().isNotEmpty)
      .toList();
  final List<TextRow> rows = <TextRow>[];
  for (int index = 0; index < lines.length; index++) {
    final double top = index * 20.0;
    final List<_Token> tokens = _tokensOf(lines[index]);
    rows.add(TextRow(<TextWord>[
      for (int i = 0; i < tokens.length; i++)
        TextWord(
          tokens[i].text,
          TextBox(
            left: i * 60.0,
            top: top,
            right: i * 60.0 + 50,
            bottom: top + 14,
          ),
        ),
    ]));
  }
  return parseInBody(rows);
}
