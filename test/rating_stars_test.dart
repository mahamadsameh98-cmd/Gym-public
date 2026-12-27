// A rating drawn as stars has to agree with the number beside it.
//
// Five gold stars next to «4.7» is a picture that says perfect, and a glance
// at the row is what people act on. The row rounds to the nearest half.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/widgets/rating_stars.dart';

void main() {
  test('the row rounds to the nearest half, never up to a perfect five', () {
    expect(RatingStars.rounded(4.7), 4.5);
    expect(RatingStars.rounded(4.2), 4.0);
    expect(RatingStars.rounded(4.24), 4.0);
    expect(RatingStars.rounded(4.25), 4.5);
    // A whole fifth star only at 4.75.
    expect(RatingStars.rounded(4.75), 5.0);
    expect(RatingStars.rounded(4.74), 4.5);
    // A single review is whole by definition, and stays whole.
    expect(RatingStars.rounded(5), 5.0);
    expect(RatingStars.rounded(3), 3.0);
    // Nothing out of range ever leaves the row.
    expect(RatingStars.rounded(0), 0.0);
    expect(RatingStars.rounded(-2), 0.0);
    expect(RatingStars.rounded(9), 5.0);
  });
}
