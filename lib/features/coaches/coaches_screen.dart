import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/catalogue/member_catalogue.dart';
import '../../data/provider_price_store.dart';
import '../../models/coach.dart';
import '../../models/priced_item.dart';
import '../../models/provider_price.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/price_pair_line.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import 'coach_profile_screen.dart';

/// The providers the member can read about: coaches and nutritionists, one
/// segment each. Only verified providers reach this list.
class CoachesScreen extends StatefulWidget {
  const CoachesScreen({super.key, required this.api, this.startAt});

  final ApiClient api;

  /// Which segment to open on, so a link from the nutrition side lands on the
  /// nutritionists rather than the coaches.
  final CoachSpecialty? startAt;

  @override
  State<CoachesScreen> createState() => _CoachesScreenState();
}

class _CoachesScreenState extends State<CoachesScreen> {
  late final MemberCatalogue _catalogue = MemberCatalogue(api: widget.api);
  late Future<List<Coach>> _all = _catalogue.coaches();
  late int _segment = widget.startAt == CoachSpecialty.nutritionist ? 1 : 0;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final CoachSpecialty wanted =
        _segment == 0 ? CoachSpecialty.coach : CoachSpecialty.nutritionist;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Coach>>(
          future: _all,
          builder: (BuildContext context, AsyncSnapshot<List<Coach>> snap) {
            final List<Coach>? all = snap.data;
            if (all == null) {
              // A refusal and a slow answer both leave the list null.
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _all = widget.api.coaches();
                }),
              );
            }
            // Promoted placement sits above the star order, and the stars
            // order everything else. A promoted card never touches a rating:
            // it only changes where the card sits.
            final List<Coach> shown =
                all.where((Coach c) => c.specialty == wanted).toList()
                  ..sort((Coach a, Coach b) {
                    if (a.promoted != b.promoted) {
                      return a.promoted ? -1 : 1;
                    }
                    return b.rating.compareTo(a.rating);
                  });
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // One title for the screen, and the two chips do the
                // splitting. A title that changes under him read as the wrong
                // title when he was on the other tab, whichever way it was
                // built, and «تغذية وتدريب» is true of both tabs at once.
                const ScreenHeader(
                  title: 'تغذية وتدريب',
                  subtitle: 'كلهم متحققين من شهاداتهم',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.sm,
                    AppSpace.lg,
                    AppSpace.md,
                  ),
                  child: Row(
                    children: <Widget>[
                      _chip(
                          t,
                          'مدربين',
                          0,
                          all
                              .where((Coach c) =>
                                  c.specialty == CoachSpecialty.coach)
                              .length),
                      const SizedBox(width: 8),
                      _chip(
                        t,
                        'تغذية',
                        1,
                        all
                            .where((Coach c) =>
                                c.specialty == CoachSpecialty.nutritionist)
                            .length,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.xxl,
                    ),
                    itemCount: shown.length,
                    itemBuilder: (BuildContext context, int i) =>
                        _card(t, shown[i]),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _chip(AppTokens t, String label, int index, int count) {
    final bool on = _segment == index;
    return GestureDetector(
      onTap: () => setState(() => _segment = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: on ? t.action : t.surface,
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: on ? t.action : t.border),
        ),
        child: Text(
          '$label · $count',
          style: TextStyle(
            color: on ? t.onAction : t.text,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _card(AppTokens t, Coach c) {
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext _) =>
              CoachProfileScreen(api: widget.api, coachId: c.id),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // His photo when he added one, his initial when he has not. Never a
          // stock portrait: a face that is not the coach is worse than a letter.
          FutureBuilder<Uint8List?>(
            future: widget.api.coachPhoto(c.id),
            builder: (BuildContext context, AsyncSnapshot<Uint8List?> shot) {
              final Uint8List? bytes = shot.data;
              return Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.tint,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.border),
                  image: bytes == null
                      ? null
                      : DecorationImage(
                          image: MemoryImage(bytes),
                          fit: BoxFit.cover,
                        ),
                ),
                child: bytes == null
                    ? Text(
                        c.name.characters.first,
                        style: TextStyle(
                          color: t.action,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
              );
            },
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 2,
                        children: <Widget>[
                          Text(c.name, style: AppText.h2(t, size: 16)),
                          // A seeded coach or nutritionist says so, the same
                          // way a seeded gym does. It wraps under the name on
                          // a narrow phone rather than pushing it off the card.
                          if (c.origin == ProviderOrigin.demo)
                            const Tag(
                              label: 'تجريبي',
                              tone: TagTone.neutral,
                              key: Key('coach-demo-tag'),
                            ),
                          if (c.promoted) ...<Widget>[
                            const SizedBox(width: 6),
                            // The same mark a gym's paid placement carries, so
                            // one paid position looks the same everywhere.
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: t.accent.withValues(alpha: 0.16),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                'مميز',
                                style: AppText.meta(t, size: 13)
                                    .copyWith(color: t.accent),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // A star figure is only ever the average of ratings
                    // members actually left. With none, the card says so.
                    if (c.reviews == 0)
                      Text(
                        'لسه مفيش تقييم',
                        style: AppText.caption(t, size: 13),
                      )
                    else ...<Widget>[
                      GymIcon(GymIcons.star, size: 13, color: t.accent),
                      const SizedBox(width: 4),
                      Text(
                        '${c.rating.toStringAsFixed(1)} '
                        '(${countLabel(c.reviews, 'تقييمات', 'تقييم', 'تقييمين')})',
                        style: AppText.meta(t, size: 13),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(c.headline, style: AppText.caption(t, size: 13)),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    GymIcon(GymIcons.pin, size: 12, color: t.textMuted),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        c.area,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.meta(t, size: 13),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // His own price when he set one: the pair he typed, with
                    // the old one struck through and the discount worked out
                    // from the two numbers. Until then, the listed session
                    // price, which is what the record actually holds.
                    Flexible(
                      child: FutureBuilder<ProviderPrice?>(
                        future: ProviderPriceStore().read(c.id),
                        builder: (BuildContext context,
                            AsyncSnapshot<ProviderPrice?> price) {
                          final ProviderPrice shown = price.data ??
                              ProviderPrice(
                                priced: PricedItem(price: c.pricePerSession),
                              );
                          return PricePairLine(
                            price: shown,
                            compact: true,
                            keyPrefix: 'coach-price-${c.id}',
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final String tag in c.tags.take(3))
                      Tag(label: tag, tone: TagTone.neutral),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
