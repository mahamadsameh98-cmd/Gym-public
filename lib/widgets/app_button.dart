import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/surfaces.dart';
import '../theme/tokens.dart';

/// How loud a button is. One primary action per screen.
///
/// [destructive] is the one tone that is not about loudness: it marks an
/// action that throws something away. It never fills, and it never sits next
/// to the neutral action it would be mistaken for.
///
/// There is no gold tone. Gold #D4AF72 is an accent: a badge, a mark, a
/// hairline. A control never wears it, so the tone was removed rather than
/// left available.
enum AppButtonTone { primary, outline, ghost, destructive }

/// The app's button: a pill, emerald when it is the primary action, an
/// emerald hairline when it is the second choice, and a bare label with an
/// arrow when it is a quiet link. The arrow always points forward in the
/// reading direction, which is the sheet's button shape.
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.tone = AppButtonTone.primary,
    this.leading,
    this.leadingWidget,
    this.arrow = true,
    this.busy = false,
    this.expand = true,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonTone tone;

  /// Optional glyph before the label.
  final GymIconData? leading;

  /// Optional image before the label, for a mark that is not ours (the Google
  /// sign-in mark). Brand marks are used as supplied, never redrawn.
  final Widget? leadingWidget;

  /// The trailing arrow. On by default: it is the sheet's primary affordance.
  final bool arrow;

  /// Shows a small spinner and blocks taps while a request is in flight.
  final bool busy;
  final bool expand;
  final double height;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final bool disabled = widget.onPressed == null || widget.busy;

    Color background;
    Color foreground;
    Color borderColor;
    double borderWidth = 1;
    switch (widget.tone) {
      case AppButtonTone.primary:
        background = disabled ? t.surface : t.action;
        foreground = disabled ? t.textFaint : t.onAction;
        borderColor = Colors.transparent;
      case AppButtonTone.outline:
        // Emerald #0F6B50 disappears on navy, so the outline tone follows the
        // mode: the lighter tint on dark, the true emerald on ivory.
        final Color emerald = t.isDark ? const Color(0xFF6FD3A8) : t.action;
        background = Colors.transparent;
        foreground = disabled ? t.textFaint : emerald;
        borderColor = disabled ? t.border : emerald;
        borderWidth = 1.2;
      case AppButtonTone.ghost:
        background = Colors.transparent;
        foreground = disabled ? t.textFaint : t.action;
        borderColor = Colors.transparent;
      case AppButtonTone.destructive:
        background = Colors.transparent;
        foreground = disabled ? t.textFaint : t.danger;
        borderColor = disabled ? t.border : t.danger.withValues(alpha: 0.55);
        borderWidth = 1.2;
    }

    final Widget content = widget.busy
        ? SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(foreground),
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            children: <Widget>[
              if (widget.leadingWidget != null) ...<Widget>[
                widget.leadingWidget!,
                const SizedBox(width: AppSpace.sm),
              ],
              if (widget.leading != null) ...<Widget>[
                GymIcon(widget.leading!, size: 18, color: foreground),
                const SizedBox(width: AppSpace.sm),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.button(t).copyWith(color: foreground),
                ),
              ),
              if (widget.arrow) ...<Widget>[
                const SizedBox(width: AppSpace.sm + 2),
                GymIcon(GymIcons.arrow, size: 18, color: foreground),
              ],
            ],
          );

    return AnimatedScale(
      scale: _pressed && !disabled ? 0.985 : 1,
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      child: GestureDetector(
        onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
        onTapCancel: disabled ? null : () => setState(() => _pressed = false),
        onTapUp: disabled ? null : (_) => setState(() => _pressed = false),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppRadius.buttonAll,
            boxShadow: widget.tone == AppButtonTone.primary && !disabled
                ? AppSurfaces.buttonGlow(t)
                : null,
          ),
          child: Material(
          color: background,
          borderRadius: AppRadius.buttonAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: disabled ? null : widget.onPressed,
            borderRadius: AppRadius.buttonAll,
            splashColor: foreground.withValues(alpha: 0.12),
            highlightColor: foreground.withValues(alpha: 0.06),
            child: Container(
              height: widget.height,
              width: widget.expand ? double.infinity : null,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
              decoration: BoxDecoration(
                borderRadius: AppRadius.buttonAll,
                // A filled primary button carries a gradient rather than one
                // flat emerald: the top edge catches the light, which is what
                // makes it read as a surface instead of a sticker.
                gradient: widget.tone == AppButtonTone.primary && !disabled
                    ? AppSurfaces.buttonGradient(t)
                    : null,
                color: widget.tone == AppButtonTone.primary && !disabled
                    ? null
                    : background,
                border: Border.all(color: borderColor, width: borderWidth),
              ),
              child: Center(child: content),
            ),
          ),
          ),
        ),
      ),
    );
  }
}
