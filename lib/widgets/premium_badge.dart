import 'package:flutter/material.dart';

import '../data/demo_flags.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The marker a premium screen carries, in the app's own voice.
///
/// It shows whether or not the member has premium, so the line between what is
/// free and what is not is legible at a glance instead of being discovered by
/// tapping something and being turned away.
class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key});

  @override
  Widget build(BuildContext context) {
    // Premium is switched off in this build: the label would claim a line the
    // app does not draw.
    if (!premiumGatesOn) {
      return const SizedBox.shrink();
    }
    final AppTokens t = TokensScope.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: t.accent, width: 1),
      ),
      child: Text(
        'المدفوعة',
        style: AppText.caption(t, size: 13).copyWith(
          color: t.accentInk,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
