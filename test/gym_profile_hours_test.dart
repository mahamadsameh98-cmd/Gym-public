// The hours on a gym's profile, when they can be said at all.
//
// The hero line carries the distance and whether the gym is open. The hours
// belong there too, but only when every branch keeps the same ones: a gym with
// three branches that open at three different times must not be given one
// number, because that number would be wrong at two of its doors.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/models/gym.dart';

GymBranch _branch(String id, String opens, String closes) => GymBranch(
      id: id,
      name: 'فرع $id',
      address: 'شارع',
      area: 'المعادي',
      distanceKm: 1,
      opensAt: opens,
      closesAt: closes,
    );

void main() {
  test('branches that keep the same hours say them once', () {
    expect(
      sharedHoursLabel(<GymBranch>[
        _branch('a', '7 ص', '11 م'),
        _branch('b', '7 ص', '11 م'),
      ]),
      '7 ص - 11 م',
    );
  });

  test('branches that disagree say nothing rather than one of them', () {
    expect(
      sharedHoursLabel(<GymBranch>[
        _branch('a', '6 ص', '12 م'),
        _branch('b', '8 ص', '10 م'),
      ]),
      '',
    );
  });

  test('a gym with no branches has no hours to state', () {
    expect(sharedHoursLabel(<GymBranch>[]), '');
  });
}
