import 'package:shared_preferences/shared_preferences.dart';

import '../../util/format.dart';

/// The unit a weight is written in.
///
/// Kilograms are what is stored: one record has one number, and it does not
/// change because the member flipped a switch. Pounds are a way of writing that
/// number, so switching the unit never rewrites a record and a personal record
/// is still compared with records made under the other unit.
enum WeightUnit { kg, lb }

extension WeightUnitText on WeightUnit {
  /// What is written beside the number.
  String get label => this == WeightUnit.kg ? 'كجم' : 'باوند';

  /// The short form used inside a sentence.
  String get short => this == WeightUnit.kg ? 'كجم' : 'رطل';

  String get key => name;

  static WeightUnit parse(String? raw) =>
      raw == 'lb' ? WeightUnit.lb : WeightUnit.kg;
}

const double _poundsPerKilogram = 2.2046226218;

/// A stored kilogram value, written in the member's unit.
double displayWeight(double kilograms, WeightUnit unit) =>
    unit == WeightUnit.kg ? kilograms : kilograms * _poundsPerKilogram;

/// A number the member typed in his unit, back to kilograms for storage.
double toKilograms(double value, WeightUnit unit) =>
    unit == WeightUnit.kg ? value : value / _poundsPerKilogram;

/// A weight with its unit, ready to print: «42.5 كجم» or «93.7 باوند».
String formatWeight(double kilograms, WeightUnit unit) =>
    '${ltr(plainFigure(displayWeight(kilograms, unit)))} ${unit.label}';

/// The same, for a number already in the member's unit, as in a field he is
/// typing into.
String formatEntered(double value, WeightUnit unit) =>
    '${ltr(plainFigure(value))} ${unit.label}';

/// Which unit this device shows. Kept beside the member's other local choices.
class WeightUnitStore {
  WeightUnitStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static const String key = 'gymreach.weight_unit.v1';

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<WeightUnit> read() async {
    final SharedPreferences prefs = await _store;
    return WeightUnitText.parse(prefs.getString(key));
  }

  Future<void> write(WeightUnit unit) async {
    final SharedPreferences prefs = await _store;
    await prefs.setString(key, unit.key);
  }
}
