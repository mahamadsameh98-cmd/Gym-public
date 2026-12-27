import 'package:flutter/material.dart';

import '../../../data/api_client.dart';
import '../../../models/gym_rating.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/gym_icons.dart';
import '../../../theme/tokens.dart';
import '../../../widgets/surface_card.dart';

/// The member's own rating for one gym.
///
/// It shows the stars only when the rules allow a rating, and says plainly why
/// when they do not. The rules themselves are enforced in the data layer, so
/// this block is the explanation, not the gate.
class RateGymCard extends StatefulWidget {
  const RateGymCard({super.key, required this.api, required this.gymId});

  final ApiClient api;
  final String gymId;

  @override
  State<RateGymCard> createState() => _RateGymCardState();
}

class _RateGymCardState extends State<RateGymCard> {
  late Future<List<Object>> _state = _load();
  bool _busy = false;
  String _error = '';

  Future<List<Object>> _load() async {
    final List<Object?> results = await Future.wait(<Future<Object?>>[
      widget.api.gymRatingBlock(widget.gymId),
      widget.api.gymRating(widget.gymId),
    ]);
    return <Object>[
      results[0] as GymRatingBlock,
      if (results[1] case final GymRating rating) rating,
    ];
  }

  void _reload() {
    setState(() {
      _state = _load();
    });
  }

  Future<void> _rate(int stars) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await widget.api.rateGym(gymId: widget.gymId, stars: stars);
      if (!mounted) {
        return;
      }
      _reload();
    } on StateError catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _error = e.message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<List<Object>>(
      future: _state,
      builder: (BuildContext context, AsyncSnapshot<List<Object>> snap) {
        final List<Object>? data = snap.data;
        if (data == null) {
          return const SizedBox.shrink();
        }
        final GymRatingBlock block = data[0] as GymRatingBlock;
        final GymRating? mine =
            data.length > 1 ? data[1] as GymRating : null;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (block == GymRatingBlock.none && mine == null) ...<Widget>[
                  Text(
                    'المدة خلصت، فالتقييم متاح مرة واحدة.',
                    style: AppText.label(t, size: 13.5),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: List<Widget>.generate(5, (int i) {
                      return Semantics(
                        button: true,
                        label: '${i + 1} نجوم',
                        child: GestureDetector(
                          key: Key('rate-gym-star-${i + 1}'),
                          onTap: _busy ? null : () => _rate(i + 1),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: GymIcon(
                              GymIcons.star,
                              size: 30,
                              color: t.accent,
                              filled: false,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ] else if (mine != null) ...<Widget>[
                  Row(
                    children: <Widget>[
                      for (int i = 0; i < 5; i++)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 4),
                          child: GymIcon(
                            GymIcons.star,
                            size: 18,
                            color: i < mine.stars ? t.accent : t.borderStrong,
                            filled: i < mine.stars,
                          ),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        'تقييمك ${mine.stars} من 5',
                        style: AppText.meta(t, size: 13),
                      ),
                    ],
                  ),
                ] else ...<Widget>[
                  // No stars at all when the rules do not allow a rating: a
                  // greyed row of them still reads as something to tap.
                  Text(
                    block.message,
                    key: const Key('rate-gym-blocked'),
                    style: AppText.meta(t, size: 13),
                  ),
                ],
                if (_error.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    _error,
                    key: const Key('rate-gym-error'),
                    style: AppText.meta(t, size: 13)
                        .copyWith(color: t.danger),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
