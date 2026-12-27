import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// How much attention a tag asks for.
enum TagTone { action, accent, neutral, danger }

/// The small pill used for badges, statuses and filter labels.
class Tag extends StatelessWidget {
  const Tag({
    super.key,
    required this.label,
    this.tone = TagTone.neutral,
    this.icon,
  });

  final String label;
  final TagTone tone;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    Color background;
    Color foreground;
    Color border;
    switch (tone) {
      case TagTone.action:
        background = t.actionSoft;
        foreground = t.isDark ? const Color(0xFF6FD3A8) : t.action;
        border = Colors.transparent;
      case TagTone.accent:
        background = t.accent;
        foreground = t.onAccent;
        border = Colors.transparent;
      case TagTone.danger:
        background = t.danger.withValues(alpha: 0.12);
        foreground = t.danger;
        border = Colors.transparent;
      case TagTone.neutral:
        background = t.surface;
        foreground = t.text;
        border = t.border;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            icon!,
            const SizedBox(width: 5),
          ],
          // Flexible so a long badge shortens inside its pill on a narrow
          // phone instead of pushing the row past the card.
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption(t, size: 13).copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A one-line label with a thin rule under it, for group titles inside cards.
class MiniLabel extends StatelessWidget {
  const MiniLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Text(
      text,
      style: AppText.overline(t, size: 12).copyWith(color: t.textMuted),
    );
  }
}
