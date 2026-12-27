import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_button.dart';

/// The price, always within reach, and out of the way when the price card is
/// already on screen.
///
/// It watches the scroll of the list it sits over and the key of the price
/// card: while that card is anywhere in view the bar hides, because the same
/// figure printed twice in a row is noise, not reassurance.
class StickyPriceBar extends StatefulWidget {
  const StickyPriceBar({
    super.key,
    required this.controller,
    required this.cardKey,
    required this.label,
    required this.cta,
    required this.onTap,
    this.buttonKey,
    this.tick,
  });

  /// Fires on every scroll of the page, whoever owns the scrollable. The
  /// controller alone was not enough: a list that does not use this controller
  /// scrolls without ever telling the bar, and the bar then sits over a price
  /// card that is already on screen.
  final ValueNotifier<double>? tick;

  /// The scroll of the page under the bar.
  final ScrollController controller;

  /// The price card on that page.
  final GlobalKey cardKey;

  final String label;
  final String cta;
  final VoidCallback onTap;
  final Key? buttonKey;

  @override
  State<StickyPriceBar> createState() => _StickyPriceBarState();
}

class _StickyPriceBarState extends State<StickyPriceBar> {
  bool _show = true;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_update);
    widget.tick?.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_update);
    widget.tick?.removeListener(_update);
    super.dispose();
  }

  void _update() {
    if (!mounted) {
      return;
    }
    final RenderObject? ro = widget.cardKey.currentContext?.findRenderObject();
    bool show;
    if (ro is! RenderBox || !ro.hasSize) {
      // Not laid out, so it is not on screen.
      show = true;
    } else {
      final double top = ro.localToGlobal(Offset.zero).dy;
      final double bottom = top + ro.size.height;
      final MediaQueryData mq = MediaQuery.of(context);
      final double viewBottom = mq.size.height - mq.padding.bottom;
      show = bottom <= 0 || top >= viewBottom;
    }
    if (show != _show) {
      setState(() => _show = show);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return IgnorePointer(
      ignoring: !_show,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        offset: _show ? Offset.zero : const Offset(0, 1.4),
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.sm,
            AppSpace.lg,
            AppSpace.md,
          ),
          decoration: BoxDecoration(
            color: t.surface,
            border: Border(top: BorderSide(color: t.border)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label(t, size: 14),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                SizedBox(
                  width: 150,
                  child: AppButton(
                    key: widget.buttonKey,
                    label: widget.cta,
                    height: 44,
                    onPressed: widget.onTap,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
