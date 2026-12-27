import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/nearby.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../coaches/coach_profile_screen.dart';
import '../gym_profile/gym_profile_screen.dart';
import '../../widgets/surface_card.dart';

/// Gyms and coaches near the member, ordered by the one rule.
///
/// Without location permission the same list is shown in the app's ordinary
/// order, with a line saying so and the way to turn it on. It is never empty
/// and never an error.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  late Future<NearbyResult> _result = widget.api.nearby();
  bool _busy = false;
  String _error = '';

  /// One fix from the device, stored as the member's own location. Nothing is
  /// typed: a coordinate is never asked for. When no fix arrives the old
  /// location stays and the screen says so.
  Future<void> _enable() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    final ({double lat, double lng})? fix =
        await widget.api.setMemberLocationFromDevice();
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (fix == null) {
        _error = 'مقدرناش نجيب موقعك دلوقتي، فالقايمة لسه بترتيبنا العادي. '
            'اتأكد إن الموقع مفتوح وإنك سامح للتطبيق.';
      }
    });
    if (fix != null) {
      setState(() {
        _result = widget.api.nearby();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<NearbyResult>(
          future: _result,
          builder: (BuildContext context, AsyncSnapshot<NearbyResult> snap) {
            final NearbyResult? result = snap.data;

            // The first provider with no place of his own: the group label
            // goes above him, and he is still drawn as a row. Before this,
            // the label replaced his row and he vanished from the list.
            String? firstUnlocatedId;
            if (result != null) {
              for (final NearbyItem i in result.items) {
                if (i.distanceKm == null) {
                  firstUnlocatedId = i.id;
                  break;
                }
              }
            }
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                ScreenHeader(
                  title: 'قريب منك',
                  subtitle: result == null
                      ? ''
                      : (result.ranked
                          ? (result.area.isEmpty
                              ? 'مرتب بالمسافة والتقييم'
                              : 'مرتب من ${result.area} بالمسافة والتقييم')
                          : 'من غير إذن الموقع، بترتيبنا العادي'),
                ),
                if (result == null)
                  AwaitingPanel(
                    error: snap.hasError ? loadSentence(snap.error!) : null,
                    onRetry: () => setState(() {
                      _result = widget.api.nearby();
                    }),
                  )
                else ...<Widget>[
                  if (!result.ranked)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'إحنا مش عارفين إنت فين، فالقايمة دي بترتيبنا العادي مش الأقرب ليك. '
                              'لو سمحت لنا بالموقع، نرتبها بالمسافة والتقييم.',
                              key: const Key('nearby-unranked-note'),
                              style: AppText.meta(t, size: 13),
                            ),
                            const SizedBox(height: 8),
                            AppButton(
                              key: const Key('nearby-enable'),
                              label: _busy ? 'بنجيب موقعك…' : 'استخدم موقعي الحالي',
                              arrow: false,
                              expand: false,
                              onPressed: _busy ? null : _enable,
                            ),
                            if (_error.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  _error,
                                  key: const Key('nearby-location-error'),
                                  style: AppText.meta(t, size: 13)
                                      .copyWith(color: t.danger),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  for (final NearbyItem item in result.items) ...<Widget>[
                    if (item.distanceKm == null &&
                        item.id == firstUnlocatedId)
                      // A provider with no place of his own cannot be ranked
                      // by distance, and his distance is not invented. He is
                      // not hidden either: he sits in his own group under the
                      // ranked ones, and the header's promise stays true for
                      // everything above this line. The label heads the group;
                      // the row under it is the provider himself.
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: _UnlocatedLabel(),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: SurfaceCard(
                        // A list you cannot open is decoration: every row opens
                        // the provider's own page, the same page the gyms list
                        // and the trainers list open, so one provider has one
                        // page whichever way the member arrives at him.
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => item.kind == NearbyKind.gym
                                ? GymProfileScreen(
                                    api: widget.api, gymId: item.id)
                                : CoachProfileScreen(
                                    api: widget.api, coachId: item.id),
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(item.name,
                                      style: AppText.label(t, size: 13.5)),
                                  Row(
                                    children: <Widget>[
                                      // A provider nobody has rated says so.
                                      // A star and a 0 reads as a bad score,
                                      // and 4.666666666666667 reads as a bug.
                                      if (item.rating > 0) ...<Widget>[
                                        GymIcon(GymIcons.star,
                                            size: 12,
                                            color: t.accent,
                                            filled: true),
                                        const SizedBox(width: 4),
                                        Text(
                                          item.rating.toStringAsFixed(1),
                                          style: AppText.meta(t, size: 13),
                                        ),
                                      ] else
                                        Text('لسه مفيش تقييم',
                                            style: AppText.meta(t, size: 13)),
                                      const SizedBox(width: 8),
                                      Text(
                                        item.kind == NearbyKind.gym
                                            ? 'جيم'
                                            : 'مدرب',
                                        style: AppText.meta(t, size: 13),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (item.distanceKm != null)
                              Text(
                                '${item.distanceKm!.toStringAsFixed(1)} كم',
                                key: Key('nearby-distance-${item.id}'),
                                style: AppText.meta(t, size: 13),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The line that separates the ranked providers from those who have not set a
/// place yet.
class _UnlocatedLabel extends StatelessWidget {
  const _UnlocatedLabel();

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Text('لسه محدّدش مكانه',
        key: const Key('nearby-unlocated-label'),
        style: AppText.caption(t, size: 13).copyWith(color: t.textMuted));
  }
}
