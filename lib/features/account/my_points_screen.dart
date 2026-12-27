import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym_share.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The member's own points, per gym.
///
/// It reports what exists rather than inventing a total: one row per gym that
/// has given him anything, each with the balance and the entries that made it
/// up. Gold stars and gold points get their own block here when that work
/// lands, so this stays one screen instead of two.
class MyPointsScreen extends StatefulWidget {
  const MyPointsScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<MyPointsScreen> createState() => _MyPointsScreenState();
}

class _MyPointsScreenState extends State<MyPointsScreen> {
  late final Future<List<GymPointsEntry>> _entries =
      widget.api.memberGymPointEntries();

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<GymPointsEntry>>(
          future: _entries,
          builder: (BuildContext context,
              AsyncSnapshot<List<GymPointsEntry>> snap) {
            final List<GymPointsEntry>? rows = snap.data;
            if (rows == null) {
              return Center(child: CircularProgressIndicator(color: t.action));
            }
            // One row per gym, keeping the order the newest entry came in.
            final Map<String, List<GymPointsEntry>> byGym =
                <String, List<GymPointsEntry>>{};
            for (final GymPointsEntry e in rows) {
              byGym.putIfAbsent(e.gymId, () => <GymPointsEntry>[]).add(e);
            }
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const ScreenHeader(
                  title: 'نقاطي',
                  subtitle: 'اللي كل جيم داه لك',
                ),
                if (byGym.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SurfaceCard(
                      child: Text(
                        'لسه مفيش جيم دالك نقاط. لو دخلت بكود جيم، الجيم يقدر يدي لك نقاط من قواعده.',
                        key: const Key('my-points-empty'),
                        style: AppText.body(t, size: 13),
                      ),
                    ),
                  )
                else
                  for (final MapEntry<String, List<GymPointsEntry>> g
                      in byGym.entries)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(g.value.first.gymName,
                                      style: AppText.label(t, size: 14)),
                                ),
                                Text(
                                  '${g.value.fold<int>(0, (int a, GymPointsEntry e) => a + e.points)} نقطة',
                                  key: Key('my-points-total-${g.key}'),
                                  style: AppText.label(t, size: 15),
                                ),
                              ],
                            ),
                            for (final GymPointsEntry e in g.value) ...<Widget>[
                              Divider(height: 18, color: t.border),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      '+${e.points} نقطة من ${e.gymName}',
                                      style: AppText.meta(t, size: 13),
                                    ),
                                  ),
                                  Text(fullDate(e.at),
                                      style: AppText.meta(t, size: 13)),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                // The place the stars work lands in, marked now so it is one
                // screen and not two later.
                const SectionHeader(title: 'النجوم الذهبية والنقاط الذهبية'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SurfaceCard(
                    child: Text(
                      'النجوم الذهبية والنقاط الذهبية هتظهر هنا لما شغل النجوم يخلص.',
                      key: const Key('my-points-gold-placeholder'),
                      style: AppText.meta(t, size: 13),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }
}
