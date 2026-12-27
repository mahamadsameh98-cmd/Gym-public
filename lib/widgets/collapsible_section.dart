import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';

/// A section of a screen that starts closed and opens when its title is
/// tapped, closes when it is tapped again.
///
/// The owner asked for this on every screen that stacks titled blocks: the
/// title is a button, nothing is laid out open on open, and the count or the
/// one line of state stays on the header while it is closed, so he can see
/// there is something inside without opening it.
///
/// The open state lives in this widget, not in the screen, so a screen that
/// refreshes under him (a booking arrives, a poll comes back) does not slam
/// the sections he opened shut. An empty section still opens and shows its own
/// sentence, which is the child's business, not this widget's.
class CollapsibleSection extends StatefulWidget {
  const CollapsibleSection({
    super.key,
    required this.title,
    required this.child,
    this.meta,
    this.initiallyOpen = false,
  });

  final String title;

  /// The count or one-line state shown on the closed header, such as
  /// «3 حجوزات». Never the content itself.
  final String? meta;

  final Widget child;
  final bool initiallyOpen;

  @override
  State<CollapsibleSection> createState() => _CollapsibleSectionState();
}

class _CollapsibleSectionState extends State<CollapsibleSection> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          button: true,
          expanded: _open,
          label: widget.title,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.xxl,
                AppSpace.lg,
                AppSpace.md,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            widget.title,
                            style: AppText.h2(t, size: 18),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (widget.meta != null) ...<Widget>[
                          const SizedBox(width: AppSpace.sm),
                          Text(widget.meta!,
                              style: AppText.caption(t, size: 13)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  AnimatedRotation(
                    turns: _open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: GymIcon(
                      GymIcons.chevron,
                      size: 15,
                      color: t.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_open) widget.child,
      ],
    );
  }
}
