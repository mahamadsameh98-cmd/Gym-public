// The desk's money, kept apart from the subscription it pays for.
//
// A collection says who paid, how much, cash or card, who took it and when. A
// closed shift says what the staff member declared against what the app
// recorded, and the difference is the number the owner asks about.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_collection_store.dart';
import 'package:gym_reach/models/gym_collection.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a collection round-trips through the device store', () async {
    final PrefsGymCollectionStore store = PrefsGymCollectionStore();
    await store.write(<GymCollection>[
      GymCollection(
        id: 'c1',
        gymId: 'p-iron',
        memberId: 'm-1',
        memberName: 'أحمد',
        amount: 750,
        method: CollectionMethod.cash,
        staffName: 'سعيد',
        at: DateTime(2026, 12, 14, 11, 30),
      ),
      GymCollection(
        id: 'c2',
        gymId: 'p-iron',
        memberId: 'm-2',
        memberName: 'منى',
        amount: 2100,
        method: CollectionMethod.card,
        staffName: 'سعيد',
        at: DateTime(2026, 12, 14, 12, 5),
      ),
    ]);
    final List<GymCollection> rows = await store.read();
    expect(rows.length, 2);
    expect(rows.first.amount, 750);
    expect(rows.first.method, CollectionMethod.cash);
    expect(rows.last.method, CollectionMethod.card);
    expect(rows.last.at, DateTime(2026, 12, 14, 12, 5));
  });

  test('a shift keeps the difference between declared and recorded', () async {
    final PrefsGymCollectionStore store = PrefsGymCollectionStore();
    await store.writeShifts(<ShiftSettlement>[
      ShiftSettlement(
        id: 's1',
        gymId: 'p-iron',
        staffName: 'سعيد',
        declaredCash: 2850,
        recordedCash: 2850,
        at: DateTime(2026, 12, 14, 22),
      ),
      ShiftSettlement(
        id: 's2',
        gymId: 'p-iron',
        staffName: 'منى',
        declaredCash: 2000,
        recordedCash: 2150,
        at: DateTime(2026, 12, 15, 22),
      ),
    ]);
    final List<ShiftSettlement> shifts = await store.readShifts();
    expect(shifts.first.difference, 0);
    // Short by 150: the owner has to ask.
    expect(shifts.last.difference, -150);
  });
}
