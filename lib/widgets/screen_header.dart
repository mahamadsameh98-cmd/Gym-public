import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';
import 'premium_badge.dart';

/// The top bar of every pushed screen: a back button, a title, an optional
/// trailing action. Kept separate so all screens share one rhythm.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.premium = false,
    this.foreground,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Overrides the title and back-button colour, for a header that sits on a
  /// dark backdrop - the auth screens put theirs on the video layer.
  final Color? foreground;

  /// Marks the screen as part of the premium layer. The marker shows whether or
  /// not the member has premium, so the free/premium line is legible at a
  /// glance instead of being discovered by being refused.
  final bool premium;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        AppSpace.sm,
      ),
      child: Row(
        children: <Widget>[
          if (Navigator.of(context).canPop())
            _CircleButton(
              key: const Key('screen-header-back'),
              onTap: () => Navigator.of(context).maybePop(),
              child: GymIcon(
                GymIcons.chevron,
                size: 18,
                color: foreground ?? t.text,
                flip: true,
              ),
            )
          else
            const SizedBox(width: AppSpace.sm),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppText.h2(t, size: 19).copyWith(
                    color: foreground,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: AppText.caption(t).copyWith(
                        color: foreground?.withValues(alpha: 0.82),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (premium) ...<Widget>[
            const PremiumBadge(),
            const SizedBox(width: AppSpace.sm),
          ],
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Material(
      color: t.surface,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// "عروض النهاردة" + an optional action on the other side.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.meta,
    this.action,
    this.onAction,
  });

  final String title;
  final String? meta;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.xxl,
        AppSpace.lg,
        AppSpace.md,
      ),
      child: Row(
        children: <Widget>[
          // The title gives way before the row does: a long provider name used
          // to overflow the header by a few pixels and paint the stripe.
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    title,
                    style: AppText.h2(t, size: 18),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (meta != null) ...<Widget>[
                  const SizedBox(width: AppSpace.sm),
                  Text(meta!, style: AppText.caption(t, size: 13)),
                ],
              ],
            ),
          ),
          if (action != null)
            InkWell(
              onTap: onAction,
              borderRadius: AppRadius.pillAll,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.sm,
                  vertical: 2,
                ),
                child: Row(
                  children: <Widget>[
                    Text(
                      action!,
                      style: AppText.caption(t, size: 13).copyWith(
                        color: t.isDark ? const Color(0xFF6FD3A8) : t.action,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 2),
                    GymIcon(
                      GymIcons.chevron,
                      size: 13,
                      color: t.isDark ? const Color(0xFF6FD3A8) : t.action,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
