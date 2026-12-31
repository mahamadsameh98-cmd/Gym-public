import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A rest timer that keeps counting while the app is away.
///
/// The countdown is not a Dart timer: a timer stops when the app is suspended,
/// and the member comes back to a number that never moved. What is kept is the
/// moment the rest ends, on the device and in the phone's own alarm, so the
/// answer after a resume is read from the clock, and the phone can ring while
/// the screen is locked.
///
/// The clock and the alarm are handed in, so the whole thing is tested without
/// a device and without waiting a real minute.

/// What rings when the rest is over.
abstract class RestAlarm {
  /// Schedules the ring for [when], replacing any ring already scheduled.
  Future<void> schedule(DateTime when, {required String title, required String body});

  /// Takes back a ring that has not happened yet.
  Future<void> cancel();
}

/// An alarm that does nothing, for a build with no notification permission.
class NoopRestAlarm implements RestAlarm {
  const NoopRestAlarm();

  @override
  Future<void> schedule(DateTime when,
      {required String title, required String body}) async {}

  @override
  Future<void> cancel() async {}
}

/// Where the end of the rest is kept between launches.
class RestTimerStore {
  RestTimerStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static String endsAtKey(String memberId) => 'rest.endsAt.v1:$memberId';
  static String lastKey(String memberId) => 'rest.last.v1:$memberId';

  Future<SharedPreferences?> _store() async {
    try {
      return _prefs ?? await SharedPreferences.getInstance();
    } on Object {
      return null;
    }
  }

  Future<DateTime?> readEndsAt(String memberId) async {
    final SharedPreferences? prefs = await _store();
    final String? raw = prefs?.getString(endsAtKey(memberId));
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> writeEndsAt(String memberId, DateTime? when) async {
    final SharedPreferences? prefs = await _store();
    if (prefs == null) {
      return;
    }
    if (when == null) {
      await prefs.remove(endsAtKey(memberId));
    } else {
      await prefs.setString(endsAtKey(memberId), when.toIso8601String());
    }
  }

  Future<Duration?> readLast(String memberId) async {
    final SharedPreferences? prefs = await _store();
    final int? seconds = prefs?.getInt(lastKey(memberId));
    return seconds == null ? null : Duration(seconds: seconds);
  }

  Future<void> writeLast(String memberId, Duration duration) async {
    final SharedPreferences? prefs = await _store();
    await prefs?.setInt(lastKey(memberId), duration.inSeconds);
  }
}

class RestTimerController extends ChangeNotifier {
  RestTimerController({
    required this.memberId,
    required this.store,
    required this.alarm,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final String memberId;
  final RestTimerStore store;
  final RestAlarm alarm;
  final DateTime Function() _now;

  /// The shortest and longest rest the screen offers: a second, and an hour.
  static const Duration shortest = Duration(seconds: 1);
  static const Duration longest = Duration(minutes: 60);
  static const Duration fallback = Duration(seconds: 60);

  /// The quick buttons, in the order they are drawn.
  static const List<Duration> quick = <Duration>[
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 3),
    Duration(minutes: 5),
  ];

  DateTime? _endsAt;
  Duration _last = fallback;
  Timer? _tick;
  bool _disposed = false;

  DateTime? get endsAt => _endsAt;

  /// The duration the screen starts from when he opens it again.
  Duration get last => _last;

  /// How much rest is left, read from the clock rather than counted down.
  Duration get remaining {
    final DateTime? end = _endsAt;
    if (end == null) {
      return Duration.zero;
    }
    final Duration left = end.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  bool get isRunning => remaining > Duration.zero;

  /// Whether [duration] is one the timer will take.
  static bool accepts(Duration duration) =>
      duration >= shortest && duration <= longest;

  /// Starts a rest. False when the duration is outside what the screen offers.
  Future<bool> start(Duration duration) async {
    if (!accepts(duration)) {
      return false;
    }
    _last = duration;
    _endsAt = _now().add(duration);
    await store.writeEndsAt(memberId, _endsAt);
    await store.writeLast(memberId, duration);
    await alarm.schedule(
      _endsAt!,
      title: 'خلصت الراحة',
      body: 'تقدر تبدأ المجموعة اللي بعدها.',
    );
    _startTicking();
    notifyListeners();
    return true;
  }

  /// Stops the countdown and takes back the ring.
  Future<void> stop() async {
    _tick?.cancel();
    _tick = null;
    _endsAt = null;
    await store.writeEndsAt(memberId, null);
    await alarm.cancel();
    notifyListeners();
  }

  /// Stops it and forgets the duration he last chose.
  Future<void> reset() async {
    await stop();
    _last = fallback;
    await store.writeLast(memberId, _last);
    notifyListeners();
  }

  /// Reads back what the device kept, and answers what is left of a rest that
  /// was running when the app went away.
  Future<void> restore() async {
    _last = await store.readLast(memberId) ?? fallback;
    final DateTime? end = await store.readEndsAt(memberId);
    if (end == null) {
      notifyListeners();
      return;
    }
    if (!end.isAfter(_now())) {
      // The rest finished while the app was away: the phone rang, and this is
      // the record of it being over.
      _endsAt = null;
      await store.writeEndsAt(memberId, null);
      notifyListeners();
      return;
    }
    _endsAt = end;
    _startTicking();
    notifyListeners();
  }

  void _startTicking() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!isRunning) {
        timer.cancel();
        _tick = null;
        _endsAt = null;
        unawaited(store.writeEndsAt(memberId, null));
      }
      if (!_disposed) {
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _tick?.cancel();
    super.dispose();
  }
}

/// «12:05» or «45 ث».
String restClock(Duration remaining) {
  if (remaining <= Duration.zero) {
    return '00:00';
  }
  final int minutes = remaining.inMinutes;
  final int seconds = remaining.inSeconds % 60;
  if (minutes == 0) {
    return '${seconds.toString().padLeft(2, '0')} ث';
  }
  return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}
