import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';

/// A rating drawn as five stars, honest about the fraction.
///
/// Five full stars beside «4.7» is a picture that says perfect while the
/// number says otherwise, and a glance at the row is what people act on. The
/// row is rounded to the nearest half: 4.7 is four full and one half, 4.2 is
/// four full and nothing, and a whole fifth star only arrives at 4.75. The
/// number stays beside the row, so the shape never carries a figure alone.
///
/// A single review passes its whole number, so its row is always whole stars:
/// a review is 1 to 5 by definition.
class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    required this.value,
    this.size = 14,
    this.color,
  });

  /// The rating, 0 to 5. Anything at or below zero draws five empty stars,
  /// which is why a provider with no ratings is not given a row at all.
  final double value;
  final double size;
  final Color? color;

  /// The rating rounded to the nearest half.
  static double rounded(double value) {
    final double clamped = value.clamp(0, 5).toDouble();
    return (clamped * 2).round() / 2;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final Color paint = color ?? t.accent;
    final double rating = rounded(value);
    final int full = rating.floor();
    final bool half = rating - full >= 0.5;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 1; i <= 5; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 2),
            child: i <= full
                ? GymIcon(GymIcons.star, size: size, color: paint, filled: true)
                : (i == full + 1 && half
                    ? SizedBox(
                        width: size,
                        height: size,
                        child: Stack(
                          children: <Widget>[
                            GymIcon(GymIcons.star,
                                size: size, color: paint, filled: false),
                            // The filled half, clipped from the side the text
                            // starts on, so it fills the right way in Arabic.
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              widthFactor: 0.5,
                              child: ClipRect(
                                child: GymIcon(GymIcons.star,
                                    size: size, color: paint, filled: true),
                              ),
                            ),
                          ],
                        ),
                      )
                    : GymIcon(GymIcons.star,
                        size: size, color: paint, filled: false)),
          ),
      ],
    );
  }
}
