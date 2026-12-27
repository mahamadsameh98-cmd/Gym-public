import 'package:flutter/material.dart';

import '../../../models/plan.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/gym_icons.dart';
import '../../../theme/tokens.dart';
import '../../../util/format.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/surface_card.dart';
import '../../../widgets/tag.dart';

/// One plan as a card: what it costs, what it includes, and the way into the
/// booking flow.
class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.offer,
    required this.onSelect,
    this.featured = false,
  });

  final PlanOffer offer;
  final VoidCallback onSelect;

  /// Draws the card with the action border, for the plan most people pick.
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      highlighted: featured,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // A wrap, not a row: a long plan name and its badge
                    // stack at 360dp instead of running past the card's edge.
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          offer.plan.name,
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (offer.badge.isNotEmpty)
                          Tag(label: offer.badge, tone: TagTone.accent),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(offer.plan.durationLabel, style: AppText.meta(t)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    egp(offer.price),
                    style: TextStyle(
                      color: t.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (offer.discounted)
                    Text(
                      thousands(offer.listPrice!),
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: 12,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (offer.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: t.tint,
                borderRadius: AppRadius.pillAll,
              ),
              child: Text(
                offer.note,
                // Emerald as text needs the lighter tint on navy.
                style: TextStyle(
                  color: t.isDark ? const Color(0xFF6FD3A8) : t.action,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          for (final String item in offer.plan.includes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: <Widget>[
                  GymIcon(GymIcons.check,
                      size: 14, color: t.action, strokeWidth: 2.4),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(item, style: AppText.body(t, size: 13)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          AppButton(
            label: 'اختار الخطة',
            tone: featured ? AppButtonTone.primary : AppButtonTone.outline,
            onPressed: onSelect,
          ),
        ],
      ),
    );
  }
}
