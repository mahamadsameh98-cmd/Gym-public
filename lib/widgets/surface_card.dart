import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/surfaces.dart';
import '../theme/tokens.dart';

/// The block every screen is built from: a rounded card, a form, a summary.
///
/// [glass] lays a frosted pane over whatever is behind the card, which is what
/// makes the sheet's cards sit on imagery and gradients. It is only meaningful
/// over a hero or a photo; on a plain page a normal card is the honest choice.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.highlighted = false,
    this.glass = false,
    this.gradient = false,
    this.radius = AppRadius.card,
    this.color,
  });

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final VoidCallback? onTap;

  /// Draws the border in the action colour: the chosen option, the next step.
  final bool highlighted;

  /// Frosted glass over the content behind the card.
  final bool glass;

  /// Fills the card with the primary gradient. Reserved for premium blocks.
  final bool gradient;

  final double radius;

  /// Overrides the card colour. Used where a card needs to sit on a hero.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final BorderRadius r = BorderRadius.circular(radius);

    final Color base = gradient ? Colors.transparent : (color ?? t.card);

    final Decoration decoration = BoxDecoration(
      borderRadius: r,
      // A gradient and a colour together let the colour win on some
      // renderers, which is what washed out the premium card in ivory.
      color: (glass || gradient) ? null : base,
      gradient: glass
          ? AppGradients.glass(t)
          : (gradient
              ? AppGradients.hero(t)
              // Every plain card carries the surface gradient: lighter at the
              // top than the bottom, so it reads as a plane catching light
              // rather than one flat rectangle of colour.
              : (color == null ? AppSurfaces.cardGradient(t) : null)),
      // The one-pixel lighter edge along the top is what the eye reads as
      // thickness on a dark ground.
      // One border, all four sides the same: a rounded box refuses a border
      // whose sides differ, and the lighter top edge is drawn by the gradient
      // itself rather than by an unequal border.
      border: Border.all(
        color: glass ? t.glassBorder : (highlighted ? t.action : t.border),
        width: highlighted ? 1.4 : 1,
      ),
      boxShadow: t.isDark || glass || gradient
          ? null
          : <BoxShadow>[
              BoxShadow(
                color: const Color(0xFF101C2C).withValues(alpha: 0.06),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
    );

    Widget box = Container(
      margin: margin,
      padding: padding,
      decoration: decoration,
      child: child,
    );

    if (glass) {
      box = ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: box,
        ),
      );
    }

    if (onTap == null) {
      return box;
    }
    return Padding(
      padding: margin,
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: r,
          splashColor: t.action.withValues(alpha: 0.10),
          highlightColor: t.action.withValues(alpha: 0.05),
          child: Container(
            padding: padding,
            decoration: (decoration as BoxDecoration).copyWith(borderRadius: r),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A label on one side, a value on the other. Used for booking reviews and
/// account details.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasise = false,
    this.ltr = false,
    this.singleLine = false,
    this.onTap,
  });

  final String label;
  final String value;
  final bool emphasise;

  /// A row that opens the thing it describes. A row with a value and no door is
  /// how a screen looks editable when it is not.
  final VoidCallback? onTap;

  /// Phone numbers and codes are LTR even in an RTL layout.
  final bool ltr;

  /// A value that must stay on one line, such as an email address: it is
  /// shrunk to fit rather than split at a dot or cut short. An address the
  /// owner cannot read is an address he cannot use.
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppText.caption(t, size: 13)),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: singleLine
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      value,
                      maxLines: 1,
                      softWrap: false,
                      textDirection: TextDirection.ltr,
                      style:
                          AppText.body(t, size: emphasise ? 16 : 14).copyWith(
                        fontWeight:
                            emphasise ? FontWeight.w700 : FontWeight.w500,
                        color: t.text,
                      ),
                    ),
                  )
                : Text(
                    value,
                    textAlign: TextAlign.end,
                    textDirection: ltr ? TextDirection.ltr : null,
                    style:
                        AppText.body(t, size: emphasise ? 16 : 14).copyWith(
                      fontWeight: emphasise ? FontWeight.w700 : FontWeight.w500,
                      color: t.text,
                    ),
                  ),
          ),
          if (onTap != null) ...<Widget>[
            const SizedBox(width: 6),
            GymIcon(GymIcons.chevron, size: 14, color: t.textMuted, flip: true),
          ],
        ],
      ),
    );
    if (onTap == null) {
      return row;
    }
    return InkWell(onTap: onTap, child: row);
  }
}
