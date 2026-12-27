import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';

/// The sheet's stat tile: a rounded block, a thin-line icon in an emerald
/// wash, the number large above a small label.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.accent = false,
    this.onTap,
  });

  final GymIconData icon;
  final String value;
  final String label;

  /// Draws the icon in gold instead of emerald, for one tile that should stand
  /// apart. Never for more than one tile in a row.
  final bool accent;

  /// Opens the thing this figure counts. A number with no door behind it is a
  /// promise the screen cannot keep.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final Color ink = accent ? t.accentInk : t.action;
    final Widget tile = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.lg,
      ),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(AppRadius.md + 2),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent ? t.accent.withValues(alpha: 0.14) : t.actionSoft,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Center(
              child: GymIcon(icon, size: 18, color: ink),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                AppText.h2(t, size: 21).copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppText.caption(t, size: 13)),
        ],
      ),
    );
    if (onTap == null) {
      return tile;
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md + 2),
      child: tile,
    );
  }
}
