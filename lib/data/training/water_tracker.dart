import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The water he drinks in a day, and the reminders that keep him at it.
///
/// Two things here are deliberate:
///
/// * The reminders are spread over the hours he is awake, not fired every hour
///   on the clock: a target of two litres and a window of eight in the morning
///   to ten at night is a glass every forty minutes, and the app works that out
///   from what he has already drunk rather than repeating a fixed schedule.
/// * He gets one nudge when he is behind, and only one. A reminder that repeats
///   is a reminder he turns off.
class WaterSettings {
  const WaterSettings({
    this.targetMl = 3000,
    this.servingMl = 250,
    this.windowStartMinute = 8 * 60,
    this.windowEndMinute = 22 * 60,
    this.manualReminders,
  });

  /// What he is aiming for in a day. A target, not a ceiling: the day keeps
  /// counting past it, because a hot day or a long session is not a mistake.
  final int targetMl;

  /// One press of the button.
  final int servingMl;

  /// The hours the reminders live in, as minutes from midnight.
  final int windowStartMinute;
  final int windowEndMinute;

  /// Times he set himself, in minutes from midnight. Null means the app works
  /// the times out from the target and the window.
  final List<int>? manualReminders;

  static const int minTargetMl = 500;
  static const int maxTargetMl = 6000;
  static const int minServingMl = 100;
  static const int maxServingMl = 1000;

  bool get usesManualReminders =>
      manualReminders != null && manualReminders!.isNotEmpty;

  /// A window that ends before it starts is not a window.
  bool get isValidWindow => windowEndMinute > windowStartMinute;

  WaterSettings copyWith({
    int? targetMl,
    int? servingMl,
    int? windowStartMinute,
    int? windowEndMinute,
    List<int>? manualReminders,
    bool clearManualReminders = false,
  }) =>
      WaterSettings(
        targetMl: targetMl ?? this.targetMl,
        servingMl: servingMl ?? this.servingMl,
        windowStartMinute: windowStartMinute ?? this.windowStartMinute,
        windowEndMinute: windowEndMinute ?? this.windowEndMinute,
        manualReminders: clearManualReminders
            ? null
            : (manualReminders ?? this.manualReminders),
      );

  /// The same settings, or null when a number is outside what the screen
  /// offers: half a litre to six, a serving of 100 ml to a litre, and a window
  /// whose end comes after its start.
  WaterSettings? validated() {
    if (targetMl < minTargetMl || targetMl > maxTargetMl) {
      return null;
    }
    if (servingMl < minServingMl || servingMl > maxServingMl) {
      return null;
    }
    if (!isValidWindow) {
      return null;
    }
    return this;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'targetMl': targetMl,
        'servingMl': servingMl,
        'windowStartMinute': windowStartMinute,
        'windowEndMinute': windowEndMinute,
        'manualReminders': manualReminders,
      };

  static WaterSettings fromJson(Map<String, dynamic> json) => WaterSettings(
        targetMl: (json['targetMl'] as num?)?.toInt() ?? 3000,
        servingMl: (json['servingMl'] as num?)?.toInt() ?? 250,
        windowStartMinute:
            (json['windowStartMinute'] as num?)?.toInt() ?? 8 * 60,
        windowEndMinute: (json['windowEndMinute'] as num?)?.toInt() ?? 22 * 60,
        manualReminders: (json['manualReminders'] as List<dynamic>?)
            ?.whereType<num>()
            .map((num n) => n.toInt())
            .toList(growable: false),
      );
}

/// Where the settings and the day's glasses live. Per account, like every
/// other record.
class WaterStore {
  WaterStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static String settingsKey(String memberId) => 'water.settings.v1:$memberId';
  static String dayKey(String memberId) => 'water.day.v1:$memberId';
  static String nudgedKey(String memberId, DateTime day) =>
      'water.nudged.v1:$memberId:${day.year}-${day.month}-${day.day}';

  Future<SharedPreferences?> _store() async {
    try {
      return _prefs ?? await SharedPreferences.getInstance();
    } on Object {
      return null;
    }
  }

  Future<WaterSettings> readSettings(String memberId) async {
    final SharedPreferences? prefs = await _store();
    final String? raw = prefs?.getString(settingsKey(memberId));
    if (raw == null || raw.isEmpty) {
      return const WaterSettings();
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return WaterSettings.fromJson(decoded);
      }
    } on Object {
      // A settings blob that cannot be read is the default settings.
    }
    return const WaterSettings();
  }

  Future<void> writeSettings(String memberId, WaterSettings settings) async {
    final SharedPreferences? prefs = await _store();
    await prefs?.setString(settingsKey(memberId), jsonEncode(settings.toJson()));
  }

  /// Today's glasses, or none when the day changed since the last one.
  Future<List<DateTime>> readDay(String memberId, DateTime now) async {
    final SharedPreferences? prefs = await _store();
    final String? raw = prefs?.getString(dayKey(memberId));
    if (raw == null || raw.isEmpty) {
      return <DateTime>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <DateTime>[];
      }
      final DateTime? saved = DateTime.tryParse(decoded['date'] as String? ?? '');
      if (saved == null ||
          saved.year != now.year ||
          saved.month != now.month ||
          saved.day != now.day) {
        return <DateTime>[];
      }
      return <DateTime>[
        for (final Object? row
            in (decoded['sips'] as List<Object?>? ?? <Object?>[]))
          if (row is String)
            if (DateTime.tryParse(row) != null) DateTime.parse(row),
      ];
    } on Object {
      return <DateTime>[];
    }
  }

  Future<void> writeDay(
      String memberId, DateTime now, List<DateTime> sips) async {
    final SharedPreferences? prefs = await _store();
    await prefs?.setString(
      dayKey(memberId),
      jsonEncode(<String, dynamic>{
        'date': DateTime(now.year, now.month, now.day).toIso8601String(),
        'sips': <String>[for (final DateTime s in sips) s.toIso8601String()],
      }),
    );
  }

  Future<bool> readNudged(String memberId, DateTime day) async {
    final SharedPreferences? prefs = await _store();
    return prefs?.getBool(nudgedKey(memberId, day)) ?? false;
  }

  Future<void> markNudged(String memberId, DateTime day) async {
    final SharedPreferences? prefs = await _store();
    await prefs?.setBool(nudgedKey(memberId, day), true);
  }
}

/// Today's water, and what to do about it next.
class WaterTracker extends ChangeNotifier {
  WaterTracker({
    required this.memberId,
    required this.store,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final String memberId;
  final WaterStore store;
  final DateTime Function() _now;

  WaterSettings _settings = const WaterSettings();
  List<DateTime> _sips = <DateTime>[];
  bool _nudged = false;

  WaterSettings get settings => _settings;
  List<DateTime> get sips => List<DateTime>.unmodifiable(_sips);

  /// How much he has drunk today.
  int get totalMl => _sips.length * _settings.servingMl;

  int get targetMl => _settings.targetMl;

  /// The line under the button: «1.25 من 2 لتر».
  String get label {
    return '${_litres(totalMl)} من ${_litres(targetMl)} لتر';
  }

  bool get reachedTarget => totalMl >= targetMl;

  /// Whether the day is over as far as the reminders are concerned.
  bool get outsideWindow => _minuteOfDay(_now()) >= _settings.windowEndMinute;

  Future<void> load() async {
    _settings = await store.readSettings(memberId);
    _sips = await store.readDay(memberId, _now());
    _nudged = await store.readNudged(memberId, _now());
    notifyListeners();
  }

  /// One glass. Answers false when the settings are unusable, so the screen
  /// never adds water it cannot count.
  Future<bool> add() async {
    if (_settings.validated() == null) {
      return false;
    }
    _sips = <DateTime>[..._sips, _now()];
    await store.writeDay(memberId, _now(), _sips);
    notifyListeners();
    return true;
  }

  /// Takes the last glass back off the day.
  Future<void> undo() async {
    if (_sips.isEmpty) {
      return;
    }
    _sips = _sips.sublist(0, _sips.length - 1);
    await store.writeDay(memberId, _now(), _sips);
    notifyListeners();
  }

  /// Answers false when the settings are outside what the screen offers, and
  /// leaves the ones in use alone.
  Future<bool> saveSettings(WaterSettings settings) async {
    final WaterSettings? ok = settings.validated();
    if (ok == null) {
      return false;
    }
    _settings = ok;
    await store.writeSettings(memberId, ok);
    notifyListeners();
    return true;
  }

  /// How much of the day's target should be done by now, by the clock.
  int get expectedByNowMl {
    final int minute = _minuteOfDay(_now());
    final int start = _settings.windowStartMinute;
    final int end = _settings.windowEndMinute;
    if (minute <= start) {
      return 0;
    }
    if (minute >= end) {
      return targetMl;
    }
    final double through = (minute - start) / (end - start);
    return (targetMl * through).round();
  }

  /// Whether he is behind enough to be worth one nudge: a whole glass behind.
  bool get isLate =>
      !reachedTarget &&
      !outsideWindow &&
      totalMl + _settings.servingMl <= expectedByNowMl;

  /// The next time a reminder should be raised, or null when there is nothing
  /// to say (target reached, outside the window, or already nudged today).
  DateTime? nextReminder() {
    if (reachedTarget || _nudged) {
      return null;
    }
    final DateTime now = _now();
    final int minute = _minuteOfDay(now);
    if (minute >= _settings.windowEndMinute ||
        minute < _settings.windowStartMinute) {
      return null;
    }
    if (_settings.usesManualReminders) {
      for (final int m in _settings.manualReminders!) {
        if (m > minute) {
          return _at(now, m);
        }
      }
      return null;
    }
    final int left = targetMl - totalMl;
    if (left <= 0) {
      return null;
    }
    final int glasses = (left / _settings.servingMl).ceil();
    final int minutesLeft = _settings.windowEndMinute - minute;
    if (minutesLeft <= 0 || glasses <= 0) {
      return null;
    }
    final int gap = (minutesLeft / glasses).floor();
    if (gap < 1) {
      return _at(now, minute + 1);
    }
    return _at(now, minute + gap);
  }

  /// The one nudge a day, and the answer to "did it already happen".
  Future<bool> takeNudge() async {
    if (_nudged || !isLate) {
      return false;
    }
    _nudged = true;
    await store.markNudged(memberId, _now());
    return true;
  }

  static int _minuteOfDay(DateTime t) => t.hour * 60 + t.minute;

  static DateTime _at(DateTime day, int minute) => DateTime(
      day.year, day.month, day.day, minute ~/ 60, minute % 60);

  /// Litres with one decimal, and no trailing «.0» on a whole litre.
  static String _litres(int millilitres) {
    final double l = millilitres / 1000;
    final String text = l.toStringAsFixed(2);
    return text
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }
}
