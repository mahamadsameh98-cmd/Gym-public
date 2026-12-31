import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/lift_log_store.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/data/training/weight_unit.dart';
import 'package:gym_reach/models/lift_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<LiftEntry> _log(PrefsLiftLogStore store,
    {int exerciseId = 73,
    String name = 'بنش برس بار',
    LiftLoad load = LiftLoad.addedPlates,
    double? weight = 40,
    int sets = 3,
    int reps = 10,
    DateTime? at,
    String? note}) {
  return store.log('m1',
      exerciseId: exerciseId,
      exerciseName: name,
      load: load,
      weightKg: weight,
      sets: sets,
      reps: reps,
      at: at ?? DateTime(2026, 12, 20),
      note: note,
      now: DateTime(2026, 12, 20, 18));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a new weight is a new record and never overwrites the one before it',
      () async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await _log(store, weight: 40, at: DateTime(2026, 12, 20));
    await _log(store, weight: 45, at: DateTime(2026, 12, 24));

    final List<LiftEntry> rows = await store.entries('m1', exerciseId: 73);
    expect(rows.length, 2);
    expect(rows.first.weightKg, 45, reason: 'newest day first');
    expect(rows.last.weightKg, 40);
    expect(rows.every((LiftEntry e) => !e.wasCorrected), isTrue);
  });

  test('a correction changes the row in place and keeps what it replaced',
      () async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    final LiftEntry made = await _log(store, weight: 40);
    final LiftEntry? fixed = await store.correct('m1',
        entryId: made.id,
        weightKg: 45,
        sets: 3,
        reps: 8,
        now: DateTime(2026, 12, 21));

    expect(fixed!.id, made.id);
    expect(fixed.weightKg, 45);
    expect(fixed.reps, 8);
    expect(fixed.replacedWeightKg, 40);
    expect(fixed.corrections, 1);
    expect(fixed.at, made.at, reason: 'the day stays unless he changes it');
    expect((await store.entries('m1')).length, 1,
        reason: 'a correction is not a second record');
  });

  test('correcting a record that is not his returns null and writes nothing',
      () async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    expect(
        await store.correct('m1',
            entryId: 'nope', weightKg: 50, sets: 3, reps: 10),
        isNull);
    expect(await store.entries('m1'), isEmpty);
  });

  test('the load convention is kept on the record itself', () async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await _log(store, exerciseId: 92, load: LiftLoad.perHand, weight: 20);
    await _log(store, exerciseId: 194, load: LiftLoad.bodyweight, weight: null);
    final List<LiftEntry> rows = await store.entries('m1');
    final LiftEntry dumbbell =
        rows.firstWhere((LiftEntry e) => e.exerciseId == 92);
    final LiftEntry bodyweight =
        rows.firstWhere((LiftEntry e) => e.exerciseId == 194);
    expect(dumbbell.load, LiftLoad.perHand);
    expect(dumbbell.loadLabel, 'للدمبل الواحد');
    expect(bodyweight.weightKg, isNull);
    expect(bodyweight.isBodyweightOnly, isTrue);
    expect(bodyweight.loadLabel, 'وزن الجسم');
  });

  test('choosing an exercise twice leaves one entry in the list', () async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await store.select('m1', 73);
    await store.select('m1', 73);
    expect(await store.selected('m1'), <int>{73});
  });

  test('removing an exercise keeps every record made on it', () async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await store.select('m1', 73);
    await _log(store, weight: 40);
    await store.unselect('m1', 73);
    expect(await store.selected('m1'), isEmpty);
    expect((await store.entries('m1', exerciseId: 73)).length, 1,
        reason: 'taking it off the list is not throwing the history away');
  });

  test('one member never sees another member\'s list or records', () async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await store.select('m1', 73);
    await _log(store);
    expect(await store.selected('m2'), isEmpty);
    expect(await store.entries('m2'), isEmpty);
  });

  test('numbers typed on an Arabic keyboard are read, not refused', () {
    expect(parseWeight('40'), 40);
    expect(parseWeight('٣٧٫٥'), 37.5);
    expect(parseWeight('37,5'), 37.5);
    expect(parseWeight(''), isNull);
    expect(parseWeight('0'), isNull, reason: 'zero is not a weight');
    expect(parseCount('١٢'), 12);
    expect(parseCount('0'), isNull);
    expect(parseCount('abc'), isNull);
  });

  test('an unreadable stored value does not take the screen down', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'lift_selected_v1:m1': 'not json',
      'lift_entries_v1:m1': '{"not":"a list"}',
    });
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    expect(await store.selected('m1'), isEmpty);
    expect(await store.entries('m1'), isEmpty);
  });

  test('a unit changes how a number is written, never what is stored', () {
    expect(displayWeight(40, WeightUnit.kg), 40);
    expect(displayWeight(40, WeightUnit.lb), closeTo(88.18, 0.01));
    expect(toKilograms(88.1849, WeightUnit.lb), closeTo(40, 0.001));
    expect(formatWeight(40, WeightUnit.kg), contains('40'));
    expect(formatWeight(40, WeightUnit.kg), contains('كجم'));
    expect(formatWeight(40, WeightUnit.lb), contains('باوند'));
  });

  test('the chosen unit survives a reload, and defaults to kilograms', () async {
    final WeightUnitStore units = WeightUnitStore();
    expect(await units.read(), WeightUnit.kg);
    await units.write(WeightUnit.lb);
    expect(await WeightUnitStore().read(), WeightUnit.lb);
  });

  test('a record carries its own id, its moment and a state from the start', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    final DateTime now = DateTime(2026, 12, 20, 18, 30);
    final LiftEntry entry = await store.log('m1',
        exerciseId: 73,
        exerciseName: 'بنش برس بار',
        load: LiftLoad.addedPlates,
        weightKg: 40,
        sets: 3,
        reps: 10,
        at: DateTime(2026, 12, 20),
        now: now);

    // The three things a later upload needs, on the row itself: a stable id,
    // the moment it was written, and whether it has gone up. Nothing uploads
    // yet, so the answer is local.
    expect(entry.id, isNotEmpty);
    expect(entry.recordedAt, now);
    expect(entry.state, LiftEntryState.local);

    // It survives a reload with all three.
    final List<LiftEntry> reread =
        await PrefsLiftLogStore().entries('m1');
    expect(reread, hasLength(1));
    expect(reread.single.id, entry.id);
    expect(reread.single.recordedAt, now);
    expect(reread.single.state, LiftEntryState.local);
  });

  test('a row written before the state existed still reads as local', () {
    final Map<String, dynamic> old = <String, dynamic>{
      'id': 'lift-1',
      'exerciseId': 73,
      'exerciseName': 'بنش',
      'load': 'addedPlates',
      'weightKg': 40,
      'sets': 3,
      'reps': 10,
      'at': '2026-12-20T00:00:00.000',
      'recordedAt': '2026-12-20T18:30:00.000',
    };
    expect(LiftEntry.fromJson(old).state, LiftEntryState.local);
  });
}
