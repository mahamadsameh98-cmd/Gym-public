import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// A mark that carries meaning, sitting in its own light.
///
/// His reference does not glow the glyph: the emerald light is inside a rounded
/// tile, behind the icon, which is why the tile reads as lit rather than
/// tinted. So this is a tile with a wash of emerald in it and a soft halo
/// behind the tile, and the glyph itself stays a flat emerald.
///
/// One glow per surface. If every icon on a screen uses this, none of them
/// read as lit, which is why it takes a [size] small enough to stay a mark and
/// is used for the things that say something: a certificate, a verified paper,
/// a completed step.
class GlowMark extends StatelessWidget {
  const GlowMark({
    super.key,
    required this.icon,
    this.size = 24,
    this.iconSize = 14,
    this.tone,
  });

  final IconData icon;
  final double size;
  final double iconSize;

  /// Gold for something exclusive, emerald for everything else. The two never
  /// sit on the same surface.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final Color ink = tone ?? t.action;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.34),
        border: Border.all(color: ink.withValues(alpha: 0.22)),
        // The halo sits behind the tile, low and wide. The sheet asks for no
        // excessive glow, so this is one soft light, not a lamp.
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: ink.withValues(alpha: 0.18),
            blurRadius: 14,
            spreadRadius: -2,
          ),
        ],
      ),
      child: Center(
        child: Icon(icon, size: iconSize, color: ink),
      ),
    );
  }
}
