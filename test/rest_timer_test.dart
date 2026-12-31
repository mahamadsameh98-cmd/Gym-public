import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/rest_timer.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The rest timer: it counts from the clock, so it is right after the app has
/// been away, and it never accepts a duration the screen does not offer.

class _Clock {
  DateTime at = DateTime(2026, 12, 31, 18);

  DateTime call() => at;

  void advance(Duration d) => at = at.add(d);
}

class _Alarm implements RestAlarm {
  DateTime? scheduled;
  bool cancelled = false;

  @override
  Future<void> schedule(DateTime when,
      {required String title, required String body}) async {
    scheduled = when;
    cancelled = false;
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
    scheduled = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Clock clock;
  late _Alarm alarm;
  late RestTimerStore store;
  late RestTimerController timer;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    clock = _Clock();
    alarm = _Alarm();
    store = RestTimerStore();
    timer = RestTimerController(
      memberId: 'm-1',
      store: store,
      alarm: alarm,
      now: clock.call,
    );
  });

  tearDown(() => timer.dispose());

  test('a rest starts, shows what is left, and rings at the end', () async {
    expect(await timer.start(const Duration(minutes: 2)), isTrue);
    expect(timer.isRunning, isTrue);
    expect(timer.remaining, const Duration(minutes: 2));
    expect(alarm.scheduled, clock.at.add(const Duration(minutes: 2)));
    expect(restClock(timer.remaining), '02:00');

    clock.advance(const Duration(seconds: 45));
    expect(timer.remaining, const Duration(minutes: 1, seconds: 15));
    expect(restClock(timer.remaining), '01:15');

    clock.advance(const Duration(minutes: 2));
    expect(timer.remaining, Duration.zero);
    expect(timer.isRunning, isFalse);
  });

  test('the rest is right after the app was away, not a frozen number',
      () async {
    await timer.start(const Duration(minutes: 5));
    // The app is killed here: nothing ticks, nothing runs. Two minutes pass.
    clock.advance(const Duration(minutes: 2));

    final RestTimerController reopened = RestTimerController(
      memberId: 'm-1',
      store: store,
      alarm: alarm,
      now: clock.call,
    );
    addTearDown(reopened.dispose);
    await reopened.restore();

    expect(reopened.isRunning, isTrue);
    expect(reopened.remaining, const Duration(minutes: 3));
  });

  test('a rest that ended while the app was away comes back as over', () async {
    await timer.start(const Duration(minutes: 1));
    clock.advance(const Duration(minutes: 2));

    final RestTimerController reopened = RestTimerController(
      memberId: 'm-1',
      store: store,
      alarm: alarm,
      now: clock.call,
    );
    addTearDown(reopened.dispose);
    await reopened.restore();

    expect(reopened.isRunning, isFalse);
    expect(reopened.remaining, Duration.zero);
    // And the record is cleared, so a second open does not resurrect it.
    expect(await store.readEndsAt('m-1'), isNull);
  });

  test('stop takes back the ring, reset forgets the duration', () async {
    await timer.start(const Duration(minutes: 3));
    expect(alarm.scheduled, isNotNull);

    await timer.stop();
    expect(alarm.cancelled, isTrue);
    expect(timer.isRunning, isFalse);
    expect(timer.last, const Duration(minutes: 3));

    await timer.reset();
    expect(timer.last, RestTimerController.fallback);
    expect(await store.readLast('m-1'), RestTimerController.fallback);
  });

  test('the limits are a second and an hour, and nothing outside them',
      () async {
    expect(RestTimerController.accepts(const Duration(seconds: 1)), isTrue);
    expect(RestTimerController.accepts(const Duration(minutes: 60)), isTrue);
    expect(RestTimerController.accepts(Duration.zero), isFalse);
    expect(RestTimerController.accepts(const Duration(minutes: 61)), isFalse);

    expect(await timer.start(Duration.zero), isFalse);
    expect(await timer.start(const Duration(minutes: 61)), isFalse);
    expect(timer.isRunning, isFalse);
    expect(alarm.scheduled, isNull);
  });

  test('the quick buttons are 30s, 1, 2, 3 and 5 minutes, all accepted', () {
    expect(RestTimerController.quick, <Duration>[
      const Duration(seconds: 30),
      const Duration(minutes: 1),
      const Duration(minutes: 2),
      const Duration(minutes: 3),
      const Duration(minutes: 5),
    ]);
    for (final Duration d in RestTimerController.quick) {
      expect(RestTimerController.accepts(d), isTrue, reason: '$d');
    }
  });

  test('one member never reads another member\'s rest', () async {
    await timer.start(const Duration(minutes: 4));
    final RestTimerController other = RestTimerController(
      memberId: 'm-2',
      store: store,
      alarm: alarm,
      now: clock.call,
    );
    addTearDown(other.dispose);
    await other.restore();
    expect(other.isRunning, isFalse);
  });
}
