/// One printed InBody report, as the app keeps it.
///
/// The numbers here are the ones a member looked at and confirmed. Nothing in
/// this file is filled by a camera on its own: a read produces values with a
/// confidence, the member sees them on the confirmation screen, and only the
/// confirmed copy is saved.
library;

/// The numbers a printed InBody report carries that the app keeps.
///
/// Weight is the one the app cannot do without: a record with no weight is not
/// a weigh-in. The rest are kept when the report prints them.
enum InBodyField {
  weight('الوزن', 'كجم', required: true),
  skeletalMuscle('العضلات', 'كجم'),
  bodyFatMass('دهون الجسم', 'كجم'),
  bodyFatPercent('نسبة الدهون', '%'),
  bodyWater('المياه', 'لتر'),
  visceralFat('الدهون الحشوية', 'مستوى'),
  bmi('مؤشر كتلة الجسم', ''),

  // The rest of what a real sheet prints and a member reads off it. They are
  // kept so the screen can show what the paper says instead of making him
  // copy half of it by hand.
  height('الطول', 'سم'),
  age('السن', 'سنة'),
  waistHip('محيط الوسط للفخذ', ''),
  inBodyScore('درجة الإن بودي', ''),
  targetWeight('الوزن المستهدف', 'كجم'),
  fatControl('التحكم في الدهون', 'كجم'),
  muscleControl('التحكم في العضلات', 'كجم'),
  bmr('معدل الحرق الأساسي', 'سعرة');

  const InBodyField(this.label, this.unit, {this.required = false});

  /// How the field is named to the member.
  final String label;

  /// The unit printed beside the number, empty when the number has none.
  final String unit;

  /// Whether a record without this number is meaningless.
  final bool required;
}

/// One number as it came off the report.
class InBodyValue {
  const InBodyValue({
    required this.value,
    this.confidence = 1,
    this.raw = '',
  });

  final double value;

  /// How sure the read was, 0..1. Anything under [shakyAt] is shown to the
  /// member as one to check rather than trusted quietly.
  final double confidence;

  /// The text the number was taken from, kept so the member can see what the
  /// camera actually saw when a number looks wrong.
  final String raw;

  static const double shakyAt = 0.8;

  bool get shaky => confidence < shakyAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'value': value,
        'confidence': confidence,
        if (raw.isNotEmpty) 'raw': raw,
      };

  static InBodyValue? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final Object? value = json['value'];
    if (value is! num) {
      return null;
    }
    final Object? c = json['confidence'];
    final Object? raw = json['raw'];
    return InBodyValue(
      value: value.toDouble(),
      confidence: c is num ? c.toDouble() : 1,
      raw: raw is String ? raw : '',
    );
  }
}

/// One weigh-in, confirmed by the member.
class InBodyReading {
  const InBodyReading({
    required this.id,
    required this.memberId,
    required this.at,
    required this.values,
  });

  final String id;
  final String memberId;
  final DateTime at;
  final Map<InBodyField, InBodyValue> values;

  double? of(InBodyField field) => values[field]?.value;

  /// Whether this record can be saved: it needs the number the app cannot do
  /// without.
  bool get isSavable => of(InBodyField.weight) != null;

  /// The fields the report printed, in the order the enum names them.
  List<InBodyField> get present =>
      InBodyField.values.where(values.containsKey).toList();

  InBodyReading copyWith({Map<InBodyField, InBodyValue>? values}) =>
      InBodyReading(
        id: id,
        memberId: memberId,
        at: at,
        values: values ?? this.values,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'at': at.toIso8601String(),
        'values': <String, dynamic>{
          for (final MapEntry<InBodyField, InBodyValue> e in values.entries)
            e.key.name: e.value.toJson(),
        },
      };

  static InBodyReading? fromJson(String memberId, Object? json) {
    if (json is! Map) {
      return null;
    }
    final Object? id = json['id'];
    final Object? at = json['at'];
    final Object? raw = json['values'];
    if (id is! String || at is! String || raw is! Map) {
      return null;
    }
    final DateTime? when = DateTime.tryParse(at);
    if (when == null) {
      return null;
    }
    final Map<InBodyField, InBodyValue> values =
        <InBodyField, InBodyValue>{};
    for (final InBodyField field in InBodyField.values) {
      final InBodyValue? v = InBodyValue.fromJson(raw[field.name]);
      if (v != null) {
        values[field] = v;
      }
    }
    return InBodyReading(id: id, memberId: memberId, at: when, values: values);
  }
}
