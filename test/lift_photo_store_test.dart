import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/lift_photo_store.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/data/training/lift_log_store.dart';
import 'package:gym_reach/models/lift_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The photo of the machine belongs to the set, and it stays on the device.
void main() {
  test('a photo is written beside the record, and removed with it', () async {
    final Directory tmp =
        await Directory.systemTemp.createTemp('gymreach-lift-photos');
    addTearDown(() async {
      if (await tmp.exists()) {
        await tmp.delete(recursive: true);
      }
    });
    final LiftPhotoStore store = LiftPhotoStore(root: tmp);
    final Uint8List bytes = Uint8List.fromList(<int>[9, 8, 7, 6, 5]);

    final String path = await store.save('lift-42', bytes);
    expect(path, contains('lift-photos'));
    expect(path, endsWith('lift-42.jpg'));
    expect(await store.exists(path), isTrue);
    expect(await File(path).readAsBytes(), bytes);

    await store.delete(path);
    expect(await store.exists(path), isFalse);
    // Removing a picture that is already gone is not an error.
    await store.delete(path);
  });

  test('the row keeps the path, and a row with no photo is complete', () {
    final LiftEntry withPhoto = LiftEntry(
      id: 'lift-1',
      exerciseId: 73,
      exerciseName: 'بنش برس بار',
      load: LiftLoad.addedPlates,
      weightKg: 40,
      sets: 3,
      reps: 10,
      at: DateTime(2026, 12, 20),
      recordedAt: DateTime(2026, 12, 20, 18),
      photoPath: '/data/lift-photos/lift-1.jpg',
    );
    final LiftEntry plain = LiftEntry(
      id: 'lift-2',
      exerciseId: 73,
      exerciseName: 'بنش برس بار',
      load: LiftLoad.addedPlates,
      weightKg: 40,
      sets: 3,
      reps: 10,
      at: DateTime(2026, 12, 20),
      recordedAt: DateTime(2026, 12, 20, 18),
    );

    expect(LiftEntry.fromJson(withPhoto.toJson()).photoPath,
        '/data/lift-photos/lift-1.jpg');
    expect(LiftEntry.fromJson(plain.toJson()).photoPath, isNull);
    // A row written before photos existed still reads.
    final Map<String, dynamic> old = plain.toJson()..remove('photoPath');
    expect(LiftEntry.fromJson(old).photoPath, isNull);
  });

  test('a photo is attached to a row that already exists', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    final LiftEntry entry = await store.log('m1',
        exerciseId: 73,
        exerciseName: 'بنش برس بار',
        load: LiftLoad.addedPlates,
        weightKg: 40,
        sets: 1,
        reps: 10,
        at: DateTime(2026, 12, 20),
        now: DateTime(2026, 12, 20, 18));

    final LiftEntry? withPhoto =
        await store.attachPhoto('m1', entry.id, '/data/lift-photos/lift-1.jpg');
    expect(withPhoto, isNotNull);
    expect(withPhoto!.photoPath, '/data/lift-photos/lift-1.jpg');
    // Everything else about the row is unchanged: the photo is an extra.
    expect(withPhoto.weightKg, 40);
    expect(withPhoto.reps, 10);
    expect(withPhoto.state, LiftEntryState.local);

    final List<LiftEntry> reread = await PrefsLiftLogStore().entries('m1');
    expect(reread.single.photoPath, '/data/lift-photos/lift-1.jpg');

    // A row that is not his is not touched.
    expect(await store.attachPhoto('m2', entry.id, '/y.jpg'), isNull);
    // And the photo can be taken off again.
    final LiftEntry? cleared = await store.attachPhoto('m1', entry.id, null);
    expect(cleared!.photoPath, isNull);
  });
}
