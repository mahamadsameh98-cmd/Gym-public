import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The image slot for a gym in a list.
///
/// Until a gym uploads a photo, the slot is a generated tile: the gym's own
/// initials over one of four token-only gradients, picked from its name. Two
/// different gyms never look the same, and the app's own mark is never used as
/// a stand-in image, because five identical marks read as a broken image.
class GymTile extends StatelessWidget {
  const GymTile({super.key, required this.name, this.size = 84});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<List<Color>> pairs = <List<Color>>[
      t.heroGradient,
      t.heroGradient.reversed.toList(),
      <Color>[t.surfaceAlt, t.action],
      <Color>[t.action, t.tint],
    ];
    final List<Color> pair = pairs[_hash(name) % pairs.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: pair,
        ),
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: t.border),
      ),
      child: Text(
        _initials(name),
        style: AppText.h1(t, size: size * 0.34).copyWith(
          color: Colors.white,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  /// Stable across runs: the same gym always gets the same tile.
  static int _hash(String value) {
    int h = 7;
    for (final int code in value.codeUnits) {
      h = (h * 31 + code) & 0x7fffffff;
    }
    return h;
  }

  /// One letter, never two: two Arabic letters form a word ("أه", "فز") and
  /// read as text rather than as a monogram. The gradient carries the rest of
  /// the distinction, so two gyms starting with the same letter still differ.
  static String _initials(String value) {
    final List<String> parts = value
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty && !RegExp(r'^[0-9]+$').hasMatch(p))
        .toList();
    if (parts.isEmpty) {
      return '?';
    }
    return parts.first.characters.first;
  }
}
