import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_equipment_store.dart';
import 'package:gym_reach/data/member_machine_store.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a machine can sit in several sections and stays one record', () async {
    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    await store.add('g1',
        name: 'بنش مستوي',
        groups: <ExerciseGroup>[ExerciseGroup.chest]);
    final List<GymEquipment> rows = await store.add('g1',
        name: 'بنش مستوي',
        groups: <ExerciseGroup>[
          ExerciseGroup.triceps,
          ExerciseGroup.shoulders,
        ]);

    expect(rows.length, 1, reason: 'the same machine is not two records');
    expect(rows.single.groups, containsAll(<ExerciseGroup>[
      ExerciseGroup.chest,
      ExerciseGroup.triceps,
      ExerciseGroup.shoulders,
    ]));
  });

  test('the owner names a machine himself, with no library exercise', () async {
    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    final List<GymEquipment> rows = await store.add('g1',
        name: 'جهاز الضهر الغريب',
        groups: <ExerciseGroup>[ExerciseGroup.back],
        load: LiftLoad.stack);

    expect(rows.single.name, 'جهاز الضهر الغريب');
    expect(rows.single.exerciseId, isNull,
        reason: 'a machine the library has never heard of is still a machine');
    expect(rows.single.load, LiftLoad.stack);
  });

  test('a rename keeps the id, so a log still points at the machine', () async {
    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    final List<GymEquipment> added = await store.add('g1',
        name: 'بنش', groups: <ExerciseGroup>[ExerciseGroup.chest]);
    final String id = added.single.id;

    final List<GymEquipment> rows = await store.rename('g1', id, 'بنش مايل');

    expect(rows.single.id, id);
    expect(rows.single.name, 'بنش مايل');
  });

  test('the same name typed twice merges instead of duplicating', () async {
    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    await store.add('g1',
        name: 'سكوات', groups: <ExerciseGroup>[ExerciseGroup.legs]);
    final List<GymEquipment> rows = await store.add('g1',
        name: '  سكوات ', groups: <ExerciseGroup>[ExerciseGroup.glutes]);

    expect(rows.length, 1);
    expect(rows.single.groups,
        containsAll(<ExerciseGroup>[ExerciseGroup.legs, ExerciseGroup.glutes]));
  });

  test('sections can be changed without touching the machine', () async {
    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    final List<GymEquipment> added = await store.add('g1',
        name: 'ليج برس', groups: <ExerciseGroup>[ExerciseGroup.legs]);
    final List<GymEquipment> rows = await store.setGroups(
        'g1', added.single.id, <ExerciseGroup>[ExerciseGroup.glutes]);
    expect(rows.single.groups, <ExerciseGroup>[ExerciseGroup.glutes]);
    expect(rows.single.name, 'ليج برس');
  });

  test('an item with no section is refused rather than hidden', () async {
    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    final List<GymEquipment> added = await store.add('g1',
        name: 'جهاز', groups: <ExerciseGroup>[ExerciseGroup.chest]);
    final List<GymEquipment> rows = await store.setGroups(
        'g1', added.single.id, <ExerciseGroup>[]);
    expect(rows.single.groups, <ExerciseGroup>[ExerciseGroup.chest]);
  });

  test('a stored row with no section is dropped when read', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrefsGymEquipmentStore.keyFor('g1'): '[{"id":"x","gymId":"g1",'
          '"name":"جهاز","groups":[],"load":"stack","addedAt":"2026-12-24"}]',
    });
    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    expect(await store.list('g1'), isEmpty);
  });

  test('removing a machine leaves the others alone', () async {
    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    final List<GymEquipment> rows = await store.add('g1',
        name: 'أ', groups: <ExerciseGroup>[ExerciseGroup.chest]);
    await store.add('g1', name: 'ب', groups: <ExerciseGroup>[ExerciseGroup.back]);
    final List<GymEquipment> after = await store.remove('g1', rows.single.id);
    expect(after.length, 1);
    expect(after.single.name, 'ب');
  });

  group('the member\'s own machines', () {
    test('a typed machine gets a negative log id of its own', () async {
      final PrefsMemberMachineStore store = PrefsMemberMachineStore();
      final List<MemberMachine> rows = await store.add('m1',
          name: 'الجهاز اللي جنب الباب',
          groups: <ExerciseGroup>[ExerciseGroup.biceps],
          load: LiftLoad.perHand);
      final List<MemberMachine> more = await store.add('m1',
          name: 'جهاز تاني', groups: <ExerciseGroup>[ExerciseGroup.chest]);

      expect(rows.single.logId, lessThan(0),
          reason: 'the library owns the positive ids');
      expect(more.length, 2);
      expect(more[1].logId, isNot(more[0].logId));
    });

    test('the same machine typed twice stays one record', () async {
      final PrefsMemberMachineStore mine = PrefsMemberMachineStore();
      await mine.add('m1',
          name: 'بنش مستوي', groups: <ExerciseGroup>[ExerciseGroup.chest]);
      final List<MemberMachine> rows = await mine.add('m1',
          name: ' بنش مستوي ',
          groups: <ExerciseGroup>[ExerciseGroup.triceps]);

      expect(rows.length, 1, reason: 'one machine, one row');
      expect(rows.single.groups,
          containsAll(<ExerciseGroup>[ExerciseGroup.chest, ExerciseGroup.triceps]));
    });

    test('a log id finds its machine back', () async {
      final PrefsMemberMachineStore store = PrefsMemberMachineStore();
      final List<MemberMachine> rows = await store.add('m1',
          name: 'جهاز', groups: <ExerciseGroup>[ExerciseGroup.abs]);
      final MemberMachine? found =
          await store.byLogId('m1', rows.single.logId);
      expect(found?.id, rows.single.id);
    });
  });
}
