import 'package:flutter/material.dart';

import '../models/provider_price.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import 'tag.dart';

/// A provider's price as a member sees it: what it costs now with its unit,
/// the old price struck through when there is one, and the discount worked out
/// from the pair rather than typed anywhere.
class PricePairLine extends StatelessWidget {
  const PricePairLine({
    super.key,
    required this.price,
    this.compact = false,
    this.keyPrefix = 'price',
  });

  final ProviderPrice price;

  /// The card in a list is tight, so the line drops to one size down.
  final bool compact;

  /// Distinguishes two of these on one screen in tests.
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final int? off = price.savingsPercent;
    final TextStyle now = (compact ? AppText.meta(t, size: 13) : AppText.meta(t, size: 13))
        .copyWith(fontWeight: FontWeight.w700, color: t.text);
    final TextStyle was = (compact ? AppText.meta(t, size: 13) : AppText.meta(t, size: 13))
        .copyWith(
      color: t.textMuted,
      decoration: TextDecoration.lineThrough,
      decorationColor: t.textMuted,
    );
    // A wrap, not a row: on a narrow card the pair and the badge move to a
    // second line instead of running off the edge.
    return Wrap(
      spacing: 6,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          ltr(price.label),
          key: Key('$keyPrefix-now'),
          style: now,
        ),
        if (off != null) ...<Widget>[
          Text(
            ltr(egp(price.priced.priceBefore!)),
            key: Key('$keyPrefix-was'),
            style: was,
          ),
          Tag(
            key: Key('$keyPrefix-off'),
            label: ltr('خصم $off%'),
            tone: TagTone.accent,
          ),
        ],
      ],
    );
  }
}
