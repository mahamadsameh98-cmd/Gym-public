import 'package:flutter/material.dart';

import '../../../data/api_client.dart';
import '../../../models/gym_rating.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/gym_icons.dart';
import '../../../theme/tokens.dart';
import '../../../util/format.dart';
import '../../../widgets/surface_card.dart';

/// What members said about this gym: the average, how many, and the ratings
/// themselves with their notes.
///
/// The average is computed from the ratings, never kept beside them: a removed
/// rating leaves the average alone to drift away from the list.
class GymRatingsSection extends StatefulWidget {
  const GymRatingsSection({
    super.key,
    required this.api,
    required this.gymId,
    required this.listedRating,
    required this.listedCount,
  });

  final ApiClient api;
  final String gymId;

  /// The rating the gym is listed with, used only while no member has rated it.
  final double listedRating;
  final int listedCount;

  @override
  State<GymRatingsSection> createState() => _GymRatingsSectionState();
}

class _GymRatingsSectionState extends State<GymRatingsSection> {
  late final Future<List<GymRating>> _ratings = widget.api.gymRatings(widget.gymId);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<List<GymRating>>(
      future: _ratings,
      builder: (BuildContext context, AsyncSnapshot<List<GymRating>> snap) {
        final List<GymRating>? rows = snap.data;
        if (rows == null) {
          return const SizedBox.shrink();
        }
        // A number only when members actually left reviews behind it. The
        // listed figure alone would put "4.9 (521)" above "no reviews yet".
        final bool mine = rows.isNotEmpty;
        final double average = mine
            ? rows.map((GymRating r) => r.stars).reduce((int a, int b) => a + b) /
                rows.length
            : 0;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (mine)
                  Row(
                    children: <Widget>[
                      GymIcon(GymIcons.star, size: 18, color: t.accent, filled: true),
                      const SizedBox(width: 6),
                      Text(
                        average.toStringAsFixed(1),
                        key: const Key('gym-rating-average'),
                        style: AppText.label(t, size: 15),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '(${countLabel(rows.length, 'تقييم', 'تقييم', 'تقييمين')})',
                        style: AppText.meta(t, size: 13),
                      ),
                    ],
                  )
                else
                  Text(
                    'لسه مفيش تقييم من الأعضاء.',
                    key: const Key('gym-rating-listed-note'),
                    style: AppText.meta(t, size: 13),
                  ),
                for (final GymRating r in rows) ...<Widget>[
                  const Divider(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(r.memberName, style: AppText.label(t, size: 13)),
                      ),
                      Text(fullDate(r.createdAt), style: AppText.meta(t, size: 13)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      for (int i = 0; i < 5; i++)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 3),
                          child: GymIcon(
                            GymIcons.star,
                            size: 13,
                            color: i < r.stars ? t.accent : t.borderStrong,
                            filled: i < r.stars,
                          ),
                        ),
                    ],
                  ),
                  if (r.note.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(r.note, style: AppText.body(t, size: 13)),
                  ],
                  // The gym's answer sits under the review it answers, so the
                  // member reads both in one place.
                  if (r.replied) ...<Widget>[
                    const SizedBox(height: AppSpace.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpace.md),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('رد الجيم', style: AppText.meta(t, size: 11)),
                          const SizedBox(height: 4),
                          Text(r.ownerReply,
                              style: AppText.body(t, size: 13)),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
