import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';

/// The app's bottom bar. Owned by the shell, not by a screen, so every tab
/// keeps the same bar.
///
/// The glyphs are the app's own thin-line set. The selected tab gets the
/// primary gradient as a small pill behind a filled white glyph, which is the
/// one place the sheet uses the gradient in navigation; the others stay muted
/// outlines.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.index,
    required this.onSelect,
  });

  final int index;
  final ValueChanged<int> onSelect;

  /// The five doors, in his order: what is new, his own progress, what is out
  /// there, what arrived, and him.
  static const List<String> labels = <String>[
    'الرئيسية',
    'تقدّمي',
    'استكشف',
    'الرسائل',
    'حسابي',
  ];

  static const List<GymIconData> icons = <GymIconData>[
    GymIcons.home,
    GymIcons.chart,
    GymIcons.search,
    GymIcons.message,
    GymIcons.person,
  ];

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Container(
      decoration: BoxDecoration(
        color: t.elevated,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        top: false,
        // 74, not 68: a two-line label at 13 over the 30px pill no longer fits
        // in 68, and a clipped nav label is worse than 6 more pixels.
        child: SizedBox(
          height: 74,
          child: Row(
            children: List<Widget>.generate(labels.length, (int i) {
              final bool active = i == index;
              return Expanded(
                child: InkWell(
                  onTap: () => onSelect(i),
                  splashColor: t.action.withValues(alpha: 0.08),
                  highlightColor: Colors.transparent,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      AnimatedContainer(
                        duration: AppMotion.base,
                        curve: AppMotion.curve,
                        width: 52,
                        height: 30,
                        decoration: BoxDecoration(
                          gradient: active ? AppGradients.navPill(t) : null,
                          borderRadius: AppRadius.pillAll,
                        ),
                        child: Center(
                          child: GymIcon(
                            icons[i],
                            size: 20,
                            // Filled only where a filled drawing exists. Filling
                            // an outline turns a calendar into a white box.
                            filled: active && icons[i].solid != null,
                            color: active ? Colors.white : t.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        labels[i],
                        style: AppText.caption(t, size: 13).copyWith(
                          color: active ? t.action : t.textMuted,
                          fontWeight:
                              active ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
