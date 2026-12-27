import 'package:flutter/material.dart';

import '../../../data/api_client.dart';
import '../../../models/gym_rating.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/gym_icons.dart';
import '../../../theme/tokens.dart';
import '../../../util/format.dart';
import '../../../widgets/surface_card.dart';

/// The owner's view of what members left on gyms, with the one action that is
/// his: taking a rating down. Removal is not the gym's, so it is not offered
/// anywhere the gym can reach.
class RatingsReviewCard extends StatefulWidget {
  const RatingsReviewCard({super.key, required this.api});

  final ApiClient api;

  @override
  State<RatingsReviewCard> createState() => _RatingsReviewCardState();
}

class _RatingsReviewCardState extends State<RatingsReviewCard> {
  late Future<List<GymRating>> _ratings = widget.api.allGymRatings();
  String _error = '';

  void _reload() {
    setState(() {
      _ratings = widget.api.allGymRatings();
    });
  }

  Future<void> _remove(GymRating r) async {
    try {
      await widget.api.removeGymRating(r.id);
      if (mounted) {
        _reload();
      }
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    }
  }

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
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (rows.isEmpty)
                  Text('لسه مفيش تقييمات من الأعضاء.',
                      key: const Key('admin-ratings-empty'),
                      style: AppText.meta(t, size: 13))
                else
                  for (final GymRating r in rows) ...<Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Text(r.memberName,
                                      style: AppText.label(t, size: 13)),
                                  const SizedBox(width: 6),
                                  for (int i = 0; i < 5; i++)
                                    GymIcon(
                                      GymIcons.star,
                                      size: 12,
                                      color: i < r.stars
                                          ? t.accent
                                          : t.borderStrong,
                                      filled: i < r.stars,
                                    ),
                                ],
                              ),
                              Text(
                                '${r.gymId} · ${fullDate(r.createdAt)}',
                                style: AppText.meta(t, size: 13),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          key: Key('remove-rating-${r.id}'),
                          onPressed: () => _remove(r),
                          child: const Text('شيل'),
                        ),
                      ],
                    ),
                    Divider(height: 16, color: t.border),
                  ],
                if (_error.isNotEmpty)
                  Text(_error,
                      key: const Key('admin-ratings-error'),
                      style: AppText.meta(t, size: 13)
                          .copyWith(color: t.danger)),
              ],
            ),
          ),
        );
      },
    );
  }
}
