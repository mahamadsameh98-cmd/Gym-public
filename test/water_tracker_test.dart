import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/water_tracker.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The water: the number under the button, the reminders spread over the day,
/// and the single nudge when he is behind.

class _Clock {
  DateTime at = DateTime(2026, 12, 31, 12);

  DateTime call() => at;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Clock clock;
  late WaterStore store;
  late WaterTracker water;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    clock = _Clock();
    store = WaterStore();
    water = WaterTracker(memberId: 'm-1', store: store, now: clock.call);
  });

  tearDown(() => water.dispose());

  test('the button says what he has drunk out of what he is aiming for',
      () async {
    await water.load();
    expect(water.label, '0 من 3 لتر');

    for (int i = 0; i < 5; i++) {
      expect(await water.add(), isTrue);
    }
    expect(water.totalMl, 1250);
    expect(water.label, '1.25 من 3 لتر');
  });

  test('the target is a target, not a ceiling', () async {
    await water.load();
    expect(water.targetMl, 3000);

    // Past three litres the day keeps counting, and a glass still lands.
    for (int i = 0; i < 13; i++) {
      expect(await water.add(), isTrue);
    }
    expect(water.totalMl, 3250);
    expect(water.reachedTarget, isTrue);
    expect(water.label, '3.25 من 3 لتر');
  });

  test('what he drank survives a reload, and a new day starts at zero',
      () async {
    await water.load();
    await water.add();
    await water.add();

    final WaterTracker reopened =
        WaterTracker(memberId: 'm-1', store: store, now: clock.call);
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.totalMl, 500);

    clock.at = DateTime(2027, 1, 1, 9);
    final WaterTracker tomorrow =
        WaterTracker(memberId: 'm-1', store: store, now: clock.call);
    addTearDown(tomorrow.dispose);
    await tomorrow.load();
    expect(tomorrow.totalMl, 0);
  });

  test('a glass can be taken back', () async {
    await water.load();
    await water.add();
    await water.add();
    await water.undo();
    expect(water.totalMl, 250);
  });

  test('settings outside what the screen offers are refused', () async {
    await water.load();
    expect(await water.saveSettings(
        const WaterSettings(targetMl: 3000, servingMl: 300)), isTrue);

    expect(await water.saveSettings(const WaterSettings(targetMl: 100)),
        isFalse);
    expect(water.settings.targetMl, 3000,
        reason: 'a refused setting must not replace the one in use');

    expect(
        await water.saveSettings(
            const WaterSettings(windowStartMinute: 22 * 60,
                windowEndMinute: 8 * 60)),
        isFalse);
    expect(water.settings.targetMl, 3000);

    await water.saveSettings(const WaterSettings(targetMl: 3000, servingMl: 300));
    expect(water.settings.servingMl, 300);
  });

  test('a serving he changed changes what the button adds', () async {
    await water.load();
    await water.saveSettings(
        const WaterSettings(targetMl: 2000, servingMl: 500));
    await water.add();
    expect(water.totalMl, 500);
    expect(water.label, '0.5 من 2 لتر');
  });

  test('being behind is measured against the clock, not the mood', () async {
    await water.load();
    // Noon, window 8 to 22: four hours of fourteen, so about 857 ml of the
    // three litres should be done. Nothing drunk is more than a glass behind.
    expect(water.expectedByNowMl, closeTo(857, 2));
    expect(water.isLate, isTrue);

    await water.add();
    await water.add();
    await water.add();
    expect(water.totalMl, 750);
    expect(water.isLate, isFalse);
  });

  test('the next reminder is worked out from what is left and the hours left',
      () async {
    await water.load();
    // Noon, nothing drunk: three litres left, twelve glasses, ten hours to go.
    final DateTime? next = water.nextReminder();
    expect(next, isNotNull);
    expect(next, DateTime(2026, 12, 31, 12, 50));

    // Once the target is reached there is nothing left to say.
    for (int i = 0; i < 12; i++) {
      await water.add();
    }
    expect(water.reachedTarget, isTrue);
    expect(water.nextReminder(), isNull);
  });

  test('outside the hours he is awake, no reminder is raised', () async {
    await water.load();
    clock.at = DateTime(2026, 12, 31, 23);
    expect(water.nextReminder(), isNull);
    clock.at = DateTime(2026, 12, 31, 7);
    expect(water.nextReminder(), isNull);
  });

  test('manual reminders are used when he set them', () async {
    await water.load();
    await water.saveSettings(const WaterSettings(
        manualReminders: <int>[9 * 60, 13 * 60, 17 * 60, 21 * 60]));
    expect(water.nextReminder(), DateTime(2026, 12, 31, 13));

    clock.at = DateTime(2026, 12, 31, 21, 30);
    expect(water.nextReminder(), isNull);
  });

  test('one nudge a day, and it is remembered', () async {
    await water.load();
    expect(await water.takeNudge(), isTrue);
    expect(await water.takeNudge(), isFalse);

    final WaterTracker reopened =
        WaterTracker(memberId: 'm-1', store: store, now: clock.call);
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(await reopened.takeNudge(), isFalse,
        reason: 'the nudge was already sent today');
  });

  test('a member who is on time is never nudged', () async {
    await water.load();
    for (int i = 0; i < 4; i++) {
      await water.add();
    }
    expect(water.isLate, isFalse);
    expect(await water.takeNudge(), isFalse);
  });

  test('one account never reads another account\'s water', () async {
    await water.load();
    await water.add();

    final WaterTracker other =
        WaterTracker(memberId: 'm-2', store: store, now: clock.call);
    addTearDown(other.dispose);
    await other.load();
    expect(other.totalMl, 0);
  });
}
