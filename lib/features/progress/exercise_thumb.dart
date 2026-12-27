import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';

/// A library picture, drawn whole inside a square frame.
///
/// The library is Workout Guide's line art: white lines on a transparent
/// canvas, drawn for a dark surface. So the frame is the card's own colour and
/// the drawing sits straight on it, with no paper behind it and no bars around
/// it. Nothing about the picture itself changes: it is drawn whole, never
/// cropped or recoloured, because the licence asks for that.
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb({
    super.key,
    required this.path,
    this.size = 48,
    this.keyPrefix = 'exercise-thumb',
    this.aspect = 1.0,
  });

  final String? path;
  final double size;
  final String keyPrefix;

  /// Width as a multiple of the height. A hero picture sits in a wider frame
  /// than a list row, and both contain the drawing rather than cropping it.
  final double aspect;

  /// Kept for screens that still want a light tile; the library itself draws
  /// on the card now.
  static const Color paper = Color(0xFFF4F1EC);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    // The artwork is a two-frame strip, roughly 4:2.8. Drawn into a square it
    // halved to about twenty pixels a frame and read as a smudge; this keeps
    // the whole strip at a size where the movement is visible, and still
    // contains it rather than cropping a frame away.
    final double width = size * aspect;
    return Container(
      width: width,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: AppRadius.smAll,
      ),
      clipBehavior: Clip.antiAlias,
      child: path == null
          ? Icon(Icons.fitness_center, size: size * 0.42, color: t.textMuted)
          : Image.asset(
              path!,
              key: Key(keyPrefix),
              width: width,
              height: size,
              fit: BoxFit.contain,
            ),
    );
  }
}
